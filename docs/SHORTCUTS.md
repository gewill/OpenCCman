# Shortcuts text conversion

The **Convert Chinese Text** action accepts a text value and one of the four
existing presets, then returns the converted text for the next action. It does
not read or change the text in an open editor. Shortcuts may start the app
process to run the action. The action is free and does not use any of the 12
daily homepage conversions.

The action is available on iOS and iPadOS 16 or later and macOS 13 or later.
OpenCCman itself continues to support iOS and iPadOS 15 and macOS 12; these
older systems simply do not show the action. Empty text returns empty text.
For file input, use **Get Text from Input** to supply text to the action.
The action processes one text value at a time and accepts up to 10 MiB of
UTF-8 text once it reaches OpenCCman.

On macOS 27.2.1, Shortcuts showed a generic error while sending a 10 MiB
sample to OpenCCman. If a long TXT document encounters this error, open the
file in OpenCCman. Files up to 10 MiB use the editor. Larger supported files
use Pro large-file conversion on Mac. See the [Mac boundary test](validation/issue-26-shortcuts/mac-system-boundary.md).

On macOS 27.2.1, one 6,300,001-byte sample saved correctly through the system
**Save File** action connected to **Convert Chinese Text**. **Count Characters**
reported a decoding error even when reading the verified file without conversion.
If you encounter this error, try **Save File** on the conversion result and check
the saved text. This observation is limited to that sample; see the
[full-output test](validation/issue-26-shortcuts/mac-system-output-20261202.md).

A macOS 27.2.1 file-chain sample lost its leading UTF-8 BOM (`EF BB BF`)
while preserving the rest of the converted text, including text after NUL.
If the file must retain its BOM, verify the saved bytes separately; this text
action does not promise original-file byte preservation. See the
[BOM and Unicode test](validation/issue-26-shortcuts/mac-system-unicode-20261202.md).

## Copy converted clipboard text

1. In Shortcuts, create a shortcut with **Get Clipboard**.
2. Add OpenCCman's **Convert Chinese Text** action. Connect its **Text** input
   to the clipboard result and choose a **Conversion Preset**. The default is
   **OpenCC Traditional**.
3. Add **Copy to Clipboard** and connect it to the conversion result.
4. Put `鼠标台湾` on the clipboard and run the shortcut. The Taiwan preset
   should produce `滑鼠臺灣` in the clipboard.

## Convert shared text

1. Create a shortcut, enable **Show in Share Sheet**, and set its input to
   **Text**.
2. Add **Convert Chinese Text**. Connect **Shortcut Input** to **Text** and
   choose a preset.
3. Add **Copy to Clipboard** or **Save File**, passing the conversion result.
4. Share selected text from another app to this shortcut and verify the next
   action receives the complete result. A source app must itself offer text
   sharing; this action does not replace text in the source app.

For the Taiwan preset, the action uses the same character and idiom rules as
the matching preset in OpenCCman. The Simplified preset does not promise full
reverse conversion of Taiwan-specific vocabulary.
