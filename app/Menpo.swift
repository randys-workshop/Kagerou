import AppKit
import ImageIO

enum Menpo {
    static func icon(size: CGFloat = 20, eyes: NSColor = .systemGreen, openness: CGFloat = 1) -> NSImage {
        NSImage(size: .init(width:size,height:size), flipped:true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.scaleBy(x:size/100,y:size/100)
            let small = size < 40
            func rgb(_ h:Int)->NSColor { NSColor(srgbRed:CGFloat(h>>16)/255,green:CGFloat(h>>8 & 255)/255,blue:CGFloat(h & 255)/255,alpha:1) }
            let ink=rgb(0x100f17), bone=rgb(0xfff1d6), gold=rgb(0xf5be5d), red=rgb(0xe44a36), wine=rgb(0x831f2a), steel=rgb(0x627993), pale=rgb(0xbdd2dc)
            func path(_ str:String,_ color:NSColor,_ bottom:NSColor? = nil){
                var tokens=str.split(separator:" ")[...]
                func n()->CGFloat {CGFloat(Double(tokens.removeFirst())!)}
                func p()->CGPoint {CGPoint(x:n(),y:n())}
                ctx.beginPath()
                while !tokens.isEmpty {
                    switch tokens.removeFirst() {
                    case "M":ctx.move(to:p())
                    case "L":ctx.addLine(to:p())
                    case "C":let a=p(),b=p();ctx.addCurve(to:p(),control1:a,control2:b)
                    case "Z":ctx.closePath()
                    default:preconditionFailure()
                    }
                }
                if let bottom {
                    let rect=ctx.boundingBoxOfPath
                    ctx.saveGState()
                    ctx.clip(using:.evenOdd)
                    let gradient=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:[color.cgColor,bottom.cgColor] as CFArray,locations:nil)!
                    ctx.drawLinearGradient(gradient,start:CGPoint(x:0,y:rect.minY),end:CGPoint(x:0,y:rect.maxY),options:[])
                    ctx.restoreGState()
                } else {ctx.setFillColor(color.cgColor);ctx.drawPath(using:.eoFill)}
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:NSColor){
                ctx.setFillColor(color.cgColor);ctx.fillEllipse(in:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
            }
            func pair(_ draw:()->Void){
                draw();ctx.saveGState();ctx.translateBy(x:100,y:0);ctx.scaleBy(x:-1,y:1);draw();ctx.restoreGState()
            }
            let brass=rgb(0xb26a27), sun=rgb(0xffdf8d), black=rgb(0x080a11)
            let iron=rgb(0x273549), rim=rgb(0x8298ad), lacquer=rgb(0xc32820)
            func stud(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
                oval(x,y+0.3,r*2.5,r*2.5,black)
                oval(x,y,r*2,r*2,brass)
                oval(x,y-0.2*r,r*1.78,r*1.45,sun)
                oval(x-0.28*r,y-0.5*r,r*0.7,r*0.54,bone)
            }
            // Kabuto bowl and overlapping neck plates.
            path("M 7 45 C 8 -5 92 -5 93 45 L 99 77 L 73 86 L 50 98 L 27 86 L 1 77 Z",iron,black)
            path("M 10 40 C 13 -3 87 -3 90 40 Z",rim,iron)
            pair {
                path("M 49 8 C 32 9 18 19 15 37 L 34 34 C 34 18 42 11 49 8 Z",steel,ink)
                path("M 48 8 C 39 11 33 19 32 33 L 29 35 C 30 20 38 11 48 8 Z",pale,steel)
                path("M 48 8 L 50 8 L 50 31 L 46 32 Z",pale,iron)
                for i in 0..<3 {
                    ctx.saveGState()
                    ctx.translateBy(x:CGFloat(-2*i),y:CGFloat(i*10))
                    path("M 10 42 L 25 46 L 32 65 L 5 55 Z",black)
                    path("M 11 44 L 24 47 L 30 62 L 6 54 Z",steel,iron)
                    path("M 6 53 L 29 60 L 30 63 L 6 55 Z",sun,brass)
                    if !small {
                        path("M 10 48 L 23 52 L 24 54 L 9 50 Z",black)
                        for j in 0..<3 {
                            ctx.saveGState()
                            ctx.translateBy(x:CGFloat(j)*4.4,y:CGFloat(j)*1.45)
                            path("M 12 46 L 14 47 L 12 52 L 10 51 Z",red,wine)
                            ctx.restoreGState()
                        }
                    }
                    ctx.restoreGState()
                }
            }
            path("M 14 39 L 86 39 L 79 69 L 70 88 L 50 99 L 30 88 L 21 69 Z",black)
            // A folded crescent with a burnished edge.
            pair {
                path("M 51 27 C 32 25 15 12 6 1 C 10 21 25 35 46 38 L 51 36 Z",bone,brass)
                path("M 6 1 C 19 20 35 27 47 31 L 51 27 C 32 25 15 12 6 1 Z",bone,sun)
                path("M 6 1 C 17 26 35 33 47 36 L 46 38 C 25 35 10 21 6 1 Z",brass,sun)
                if !small {
                    path("M 12 9 C 23 21 37 28 47 31 L 46 32 C 33 28 22 22 12 9 Z",bone)
                }
            }
            path("M 3 36 C 27 36 38 32 50 30 C 62 32 73 36 97 36 L 93 47 L 72 43 L 50 49 L 28 43 L 7 47 Z",black)
            pair {
                path("M 3 35 C 23 35 36 32 50 29 L 50 46 C 35 40 21 41 6 44 Z",red,wine)
                path("M 3 35 C 23 35 36 32 50 29 L 50 31 C 35 34 19 37 4 36 Z",sun,brass)
                path("M 6 44 C 23 38 37 39 50 43 L 50 46 C 35 40 21 41 6 44 Z",lacquer,ink)
                if !small { stud(12,39,1.2); stud(19,38.2,1.1) }
            }
            path("M 50 15 L 61 29 L 50 44 L 39 29 Z",black)
            path("M 50 17 L 59 29 L 50 42 L 41 29 Z",sun,brass)
            path("M 50 17 L 50 29 L 41 29 Z M 50 29 L 59 29 L 50 42 Z",bone,gold)
            path("M 50 22 L 55 29 L 50 36 L 45 29 Z",wine,red)
            path("M 50 22 L 50 30 L 45 29 Z",rgb(0xff9062))
            // Inset, animated eye slits.
            pair {
                path("M 18 44 C 28 41 39 44 47 50 L 44 57 L 26 54 Z",iron,black)
                ctx.saveGState()
                ctx.translateBy(x:0,y:50)
                ctx.scaleBy(x:1,y:max(0.012,openness))
                let socket="M 21 -5 C 30 -4 38 -3 44 4 C 32 6 25 3 21 -5 Z"
                if !small {ctx.setShadow(offset:.zero,blur:size*0.037,color:eyes.withAlphaComponent(0.7).cgColor)}
                if small {oval(33,0,21,10,eyes)}
                else {
                    path(socket,eyes,eyes.blended(withFraction:0.28,of:.white) ?? eyes)
                    path("M 25 -3 C 33 -2 38 0 41 3 C 32 2 29 1 25 -3 Z",NSColor.white.withAlphaComponent(0.52))
                }
                ctx.restoreGState()
                path("M 17 49 L 25 55 L 43 58 L 46 65 L 34 64 L 23 69 Z",red,wine)
                path("M 17 49 L 25 55 L 43 58 L 38 60 L 24 57 Z",rgb(0xff8260),lacquer)
                path("M 23 69 L 34 64 L 44 65 L 34 67 L 26 73 Z",brass,gold)
                path("M 24 70 L 29 72 L 36 83 L 49 86 L 50 97 L 31 86 Z",lacquer,wine)
                path("M 31 82 L 49 86 L 50 90 L 34 86 Z",red,wine)
                if !small {
                    stud(26,61,1.25)
                    path("M 33 88 L 48 94 L 48 96 Z",gold)
                    path("M 21 55 L 23 64 L 26 67 L 25 69 L 22 66 Z",iron)
                }
            }
            path("M 50 44 L 55 52 L 60 60 L 56 65 L 50 63 L 44 65 L 40 60 L 45 52 Z",rim,iron)
            path("M 50 44 L 50 60 L 41 60 Z",pale,steel)
            path("M 50 44 L 59 60 L 50 60 Z",steel,iron)
            pair {
                path("M 42 60 L 47 61 L 48 64 L 44 63 Z",black)
                path("M 49 65 C 40 60 36 74 22 65 C 30 76 40 70 49 68 Z",bone,brass)
                path("M 29 69 L 39 71 L 37 82 C 34 78 31 75 29 69 Z",bone,gold)
                path("M 29 69 L 33 73 L 37 82 C 34 78 31 75 29 69 Z",bone)
                if !small {path("M 42 72 L 49 71 L 49 76 L 43 75 Z M 42 81 L 44 78 L 49 79 L 49 82 Z",sun,brass)}
            }
            if small {path("M 40 74 L 50 71 L 60 74 L 50 80 Z",sun)}
            return true
        }
    }
}

#if MENPO_PREVIEW
let folder=URL(fileURLWithPath:"outputs")
let states:[(String,NSColor)] = [("Ready",.init(srgbRed:0.10,green:1,blue:0.49,alpha:1)),("Loading",.systemYellow),("Generating",.systemRed)]
func bitmap(_ width:Int,_ height:Int,_ draw:()->Void)->CGImage {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:32)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)!
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}
func save(_ image:CGImage,_ name:String){
    try! NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name))
}
save(bitmap(2048,2048){Menpo.icon(size:2048,eyes:states[0].1).draw(at:.zero,from:.zero,operation:.sourceOver,fraction:1)},"Menpo-HD.png")
let dest=CGImageDestinationCreateWithURL(folder.appendingPathComponent("Menpo.gif") as CFURL,"com.compuserve.gif" as CFString,90,nil)!
CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
for f in 0..<90 {autoreleasepool {
    let phase=f/30
    let t=Double(f%30)
    let amount=phase==0 ? 1 : 0.67+0.33*cos(t*Double.pi*(phase==1 ? 2 : 4)/30)
    let glow=states[phase].1.blended(withFraction:1-amount,of:.black)!
    let open=phase==0 ? min(1,abs(t-17)/1.6) : 1
    let image=bitmap(480,444){
        NSColor(white:0.085,alpha:1).setFill()
        NSRect(x:0,y:0,width:480,height:444).fill()
        Menpo.icon(size:348,eyes:glow,openness:open).draw(in:NSRect(x:66,y:73,width:348,height:348))
        let context=NSGraphicsContext.current!.cgContext
        context.scaleBy(x:2,y:2)
        Menpo.icon(size:20,eyes:glow,openness:open).draw(in:NSRect(x:75,y:8,width:20,height:20))
        NSAttributedString(string:states[phase].0,attributes:[.font:NSFont.systemFont(ofSize:12,weight:.medium),.foregroundColor:NSColor.white]).draw(at:NSPoint(x:101,y:11))
    }
    if f==0 {save(image,"Menpo-preview.png")}
    CGImageDestinationAddImage(dest,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.07]] as CFDictionary)
}}
precondition(CGImageDestinationFinalize(dest))
#endif
