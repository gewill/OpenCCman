import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let directory = URL(fileURLWithPath:CommandLine.arguments[1])
for (name,label,dense) in [("dense.png","OLD OCR CANCEL 73194628",true),("new.png","NEW OCR REOPEN 85920731",false)] {
 let size=3072
 let image=NSImage(size:NSSize(width:size,height:size))
 image.lockFocus()
 NSColor.white.setFill();NSRect(x:0,y:0,width:size,height:size).fill()
 let style:[NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:dense ? 64:90),.foregroundColor:NSColor.black]
 let lines=dense ? 42:5
 for n in 0..<lines {
 let text=dense ? "\(label) \(n) 头发和干杯 软件鼠标 繁體中文 " : label
 (text as NSString).draw(at:NSPoint(x:50,y:CGFloat(size-130-n*(dense ? 68:150))),withAttributes:style)
 }
 image.unlockFocus()
 let data=image.tiffRepresentation!;let source=CGImageSourceCreateWithData(data as CFData,nil)!
 let cg=CGImageSourceCreateImageAtIndex(source,0,nil)!
 let out=CGImageDestinationCreateWithURL(directory.appendingPathComponent(name) as CFURL,UTType.png.identifier as CFString,1,nil)!
 CGImageDestinationAddImage(out,cg,nil);precondition(CGImageDestinationFinalize(out))
}
