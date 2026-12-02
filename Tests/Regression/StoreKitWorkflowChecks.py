#!/usr/bin/env python3
"""Exercise the workflow event policy and the actual fail-closed shell gate."""
import json
from pathlib import Path
import re
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]
workflow = json.loads(subprocess.check_output([
    'ruby', '-ryaml', '-rjson', '-e',
    'puts JSON.generate(YAML.load_file(ARGV[0]))',
    str(ROOT / '.github/workflows/app-regression.yml')], text=True))
jobs = workflow['jobs']


def enabled(expression, event, flags):
    expression = expression.replace('always()', 'True')
    expression = expression.replace('github.event_name', repr(event))
    expression = re.sub(r'inputs\.(\w+)', lambda m: str(flags.get(m[1], False)), expression)
    expression = expression.replace('&&', ' and ').replace('||', ' or ')
    expression = re.sub(r'!(?!=)', ' not ', expression)
    return eval(expression.strip(), {'__builtins__': {}}, {})


class StoreKitWorkflowChecks(unittest.TestCase):
    def test_original_event_scope_is_preserved(self):
        # Frozen pre-split event scope; no Git history is needed on shallow CI checkouts.
        original_condition = "github.event_name != 'workflow_dispatch' || (!inputs.measure_app_baseline && !inputs.compare_workspace_editor && !inputs.build_window_lifecycle && !inputs.automatic_window_lifecycle && !inputs.cycle_window_lifecycle && !inputs.document_window_lifecycle && !inputs.profile_document_stages && !inputs.active_anchor_window_lifecycle && !inputs.diagnose_editor_anchor && !inputs.diagnose_window_lifetime)"
        self.assertEqual(jobs['storekit']['if'], original_condition)
        self.assertEqual(jobs['regression']['if'], f'always() && ({original_condition})')
        flags = re.findall(r'inputs\.(\w+)', original_condition)
        for event in ['pull_request', 'push', 'workflow_dispatch']:
            for selected in [None, *flags]:
                values = {selected: True} if selected else {}
                expected = event != 'workflow_dispatch' or selected is None
                for job in ['storekit', 'regression']:
                    with self.subTest(event=event, selected=selected, job=job):
                        self.assertEqual(enabled(jobs[job]['if'], event, values), expected)

    def test_gate_runs_last_and_only_accepts_success(self):
        regression = jobs['regression']
        self.assertEqual(regression['name'], 'App Regression')
        self.assertEqual(regression['needs'], 'storekit')
        self.assertNotIn('continue-on-error', regression)
        gate = regression['steps'][-1]
        self.assertEqual(gate['name'], 'Require StoreKit success')
        self.assertEqual(gate['if'], 'always()')
        self.assertEqual(gate['env']['STOREKIT_RESULT'], '${{ needs.storekit.result }}')
        for result in ['success', 'failure', 'skipped', 'cancelled', '']:
            completed = subprocess.run(['bash', '-e', '-c', gate['run']],
                                       env={'STOREKIT_RESULT': result}, capture_output=True)
            with self.subTest(result=result):
                self.assertEqual(completed.returncode == 0, result == 'success')
        self.assertTrue(all('continue-on-error' not in step for step in regression['steps']))

    def test_toolchain_and_artifact_are_owned_by_storekit(self):
        store = jobs['storekit']
        self.assertEqual(store['runs-on'], 'xcode-27')
        self.assertEqual(store['env']['DEVELOPER_DIR'], '/Applications/Xcode_27.2.app/Contents/Developer')
        self.assertEqual(jobs['regression']['env']['DEVELOPER_DIR'], '/Applications/Xcode_26.3.app/Contents/Developer')
        artifacts = [s for s in store['steps'] if s.get('name') == 'Upload StoreKit failure evidence']
        self.assertEqual(len(artifacts), 1)
        self.assertEqual(artifacts[0]['if'], 'failure() || cancelled()')
        self.assertIn('StoreKit.xcresult', artifacts[0]['with']['path'])
        self.assertFalse(any('check-storekit.sh' in s.get('run', '') for s in jobs['regression']['steps']))


if __name__ == '__main__':
    unittest.main()
