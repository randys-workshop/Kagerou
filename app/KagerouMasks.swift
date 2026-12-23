import AppKit
import ImageIO

enum KagerouMask: String, CaseIterable {
    case hannya = "Hannya", tengu = "Tengu", menpo = "Menpō"
    case shishi = "Shishi", hyottoko = "Hyottoko", karasu = "Karasu Tengu"

    func icon(size: CGFloat = 20, eyes: NSColor = .systemGreen, openness: CGFloat = 1) -> NSImage {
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
            func eye(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ tilt:CGFloat=0){
                ctx.saveGState();ctx.translateBy(x:x,y:y);ctx.rotate(by:tilt)
                oval(0,0,w+7,h+6,ink)
                oval(0,0,w,(small ? max(10,h) : h)*openness,eyes)
                if !small && openness > 0.65 {oval(-w*0.19,-h*0.16,2.6,1.8,.white)}
                ctx.restoreGState()
            }
            switch self {
            case .hannya:
                path("M 50 14 C 11 12 4 43 18 63 L 27 71 L 31 90 L 44 98 L 56 98 L 69 90 L 73 71 L 82 63 C 96 43 89 12 50 14 Z",bone,rgb(0xc38c60))
                pair {
                    path("M 14 30 C 10 20 11 8 14 1 C 17 9 22 18 31 22 L 25 33 Z",bone,gold)
                    path("M 9 28 C 20 30 24 19 44 30 L 49 40 C 33 29 26 42 9 28 Z",ink)
                    path("M 13 40 L 6 46 L 17 63 L 30 66 L 39 56 L 23 58 Z",red,wine)
                    eye(32,46,17,10,0.33)
                    path("M 44 49 L 38 61 L 49 64 L 43 59 Z",ink)
                    if !small {path("M 17 18 L 21 27 L 26 25 Z M 31 17 L 47 23 L 47 26 Z",wine)}
                }
                path("M 23 64 C 39 73 61 73 77 64 L 64 89 L 50 94 L 36 89 Z",ink)
                path("M 39 87 C 43 79 57 79 61 87 L 50 91 Z",red)
                pair {path("M 29 68 L 40 71 L 38 84 Z M 41 71 L 49 72 L 48 77 L 44 77 Z",bone)}
            case .tengu:
                path("M 46 16 C 71 5 93 22 91 47 L 83 69 L 91 82 L 78 80 L 80 94 L 65 89 L 55 100 L 41 91 L 29 92 L 38 77 L 38 47 Z",bone,rgb(0x9aadb7))
                path("M 36 18 L 47 4 L 66 3 L 76 18 L 59 23 Z",steel,ink)
                path("M 46 9 L 65 8 L 67 12 L 44 14 Z",gold)
                path("M 34 29 C 43 15 69 15 76 31 L 71 51 C 88 38 91 59 72 63 L 64 79 L 43 85 L 33 78 L 38 65 L 9 60 C -2 59 0 47 10 47 L 31 47 Z",rgb(0xff6746),wine)
                path("M 6 51 C 17 52 34 50 37 47 L 33 55 L 6 54 Z",rgb(0xff9970))
                eye(46,39,17,10,-0.29)
                path("M 30 30 C 47 30 57 17 73 27 C 57 26 54 37 34 36 Z M 33 64 C 45 56 57 59 67 69 L 82 68 C 63 81 54 64 41 70 L 25 71 Z",bone)
                path("M 37 74 L 56 72 L 45 79 Z M 74 56 C 77 44 87 52 79 57 L 81 52 Z",ink)
                if !small {path("M 50 85 L 55 95 L 61 80 L 55 86 Z M 75 70 L 82 77 L 72 75 Z",steel)}
            case .menpo:
                path("M 7 47 C 7 1 93 1 93 47 L 99 74 L 77 84 L 50 98 L 23 84 L 1 74 Z",steel,ink)
                path("M 13 39 L 50 31 L 87 39 L 78 72 L 50 92 L 22 72 Z",ink)
                pair {
                    path("M 49 8 C 31 10 19 22 16 37 L 29 35 C 31 18 42 13 49 8 Z",pale,steel)
                    path("M 48 29 C 29 25 18 13 8 1 C 11 20 21 33 44 38 Z",bone,gold)
                    path("M 2 38 L 47 33 L 50 42 L 26 42 L 5 48 Z",rgb(0xc64133),wine)
                    eye(33,49,19,9,0.21)
                    path("M 15 52 L 30 59 L 42 56 L 47 64 L 31 66 L 23 74 Z M 26 76 L 49 81 L 50 92 L 33 85 Z",red,wine)
                    path("M 19 60 L 36 65 L 29 68 Z M 31 69 L 42 72 L 39 79 Z",bone)
                    for i in 0..<3 {ctx.saveGState();ctx.translateBy(x:CGFloat(-i*2),y:CGFloat(i*9));path("M 9 48 L 14 51 L 19 59 L 7 54 Z",gold);ctx.restoreGState()}
                }
                path("M 50 18 L 58 28 L 50 41 L 42 28 Z",gold)
                path("M 50 47 L 59 62 L 50 65 L 41 62 Z",pale,steel)
                path("M 41 74 L 50 71 L 59 74 L 50 78 Z",gold)
            case .shishi:
                oval(50,48,89,80,wine)
                pair {
                    for (x,y) in [(14,24),(31,17),(16,62),(12,44)] {
                        oval(CGFloat(x),CGFloat(y),24,24,gold)
                        oval(CGFloat(x),CGFloat(y),17,17,red)
                        oval(CGFloat(x+2),CGFloat(y),10,10,wine)
                        oval(CGFloat(x+3),CGFloat(y-1),5,5,gold)
                    }
                }
                path("M 50 10 C 29 7 9 32 18 58 L 12 73 L 25 92 L 50 98 L 75 92 L 88 73 L 82 58 C 91 32 71 7 50 10 Z",red,wine)
                pair {
                    oval(30,40,32,31,bone);oval(30,40,26,26,gold)
                    eye(30,40,15,15)
                    path("M 7 34 C 20 4 39 16 47 31 C 27 20 18 26 7 34 Z",bone)
                    path("M 48 49 C 21 37 7 69 30 67 C 40 67 38 55 27 60 C 34 50 41 63 50 64 Z",gold)
                }
                oval(50,15,13,15,gold);oval(50,15,7,9,wine)
                oval(50,55,24,15,ink)
                path("M 15 65 C 38 73 62 73 85 65 L 73 86 L 50 91 L 27 86 Z",ink)
                pair {
                    path("M 20 67 L 30 70 L 28 82 Z M 32 71 L 40 72 L 39 78 L 34 77 Z M 42 72 L 49 72 L 49 78 L 43 78 Z",bone)
                }
                path("M 33 85 C 39 79 61 79 67 85 L 50 89 Z",red)
            case .hyottoko:
                oval(50,50,82,95,rgb(0x4461a0))
                for i in 0..<16 {
                    let a=Double(i)*Double.pi/8
                    oval(50+36*cos(a),50+42*sin(a),5.5,5.5,bone)
                }
                path("M 27 21 C 45 7 78 19 81 46 C 86 75 64 93 45 89 C 15 85 10 37 27 21 Z",bone,rgb(0xe99c6c))
                oval(31,58,12,8,rgb(0xe08268));oval(70,61,13,8,rgb(0xe08268))
                path("M 21 32 C 27 19 40 18 44 28 C 36 24 29 29 21 32 Z M 54 30 C 62 33 69 36 77 31 C 72 41 58 39 54 30 Z",ink)
                eye(34,42,16,17);eye(65,46,14,7,-0.15)
                path("M 48 42 C 49 53 38 54 44 60 C 49 64 57 60 59 57 L 53 55 L 50 58 Z",rgb(0x9e432c))
                oval(63,74,28,24,wine);oval(64,72,24,19,red);oval(67,72,12,13,ink)
                path("M 32 62 C 29 69 34 76 44 77 C 37 73 35 67 37 63 Z",wine)
                path("M 66 86 C 82 81 95 86 98 96 L 82 93 L 74 100 Z",rgb(0x708ecd))
            case .karasu:
                pair {
                    path("M 50 15 C 26 23 13 17 3 9 C 2 24 10 33 17 37 L 1 33 L 15 53 L 4 51 L 24 72 L 15 71 L 43 92 L 50 82 Z",rgb(0x90b9c3),rgb(0x263453))
                    path("M 5 17 L 33 36 L 18 32 Z M 8 39 L 28 50 L 18 49 Z M 13 57 L 34 70 L 24 67 Z",ink)
                }
                path("M 50 8 L 82 26 L 78 55 L 50 89 L 22 55 L 18 26 Z",rgb(0x475778),ink)
                path("M 34 18 L 39 3 L 61 3 L 66 18 L 50 25 Z",red,wine)
                path("M 34 16 L 50 20 L 66 16 L 66 20 L 50 25 L 34 20 Z",gold)
                pair {
                    eye(31,43,19,10,0.32)
                    path("M 10 24 C 27 32 36 24 49 42 C 31 34 26 39 10 24 Z",bone,pale)
                    path("M 21 53 L 33 54 L 35 67 Z",pale)
                }
                path("M 50 39 C 34 52 28 70 50 99 C 72 70 66 52 50 39 Z",gold,rgb(0xa65927))
                path("M 50 43 C 41 54 35 67 50 95 Z",bone,gold)
                pair {path("M 40 66 C 40 60 43 56 46 56 L 44 63 Z",ink)}
            }
            return true
        }
    }
}

#if MASK_PREVIEW
let folder=URL(fileURLWithPath:"outputs")
let states:[(String,NSColor)] = [("Ready",.init(srgbRed:0.10,green:1,blue:0.49,alpha:1)),("Loading",.systemYellow),("Generating",.systemRed)]
func sheet(_ frame:Int)->CGImage {
    let c=NSImage(size:NSSize(width:660,height:458))
    c.lockFocusFlipped(true)
    NSColor(white:0.095,alpha:1).setFill()
    NSRect(x:0,y:0,width:660,height:458).fill()
    func label(_ str:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ color:NSColor){
        let s=NSAttributedString(string:str,attributes:[.font:NSFont.systemFont(ofSize:size,weight:.medium),.foregroundColor:color])
        s.draw(at:CGPoint(x:x-s.size().width/2,y:y))
    }
    let state=states[frame/30]
    for (i,m) in KagerouMask.allCases.enumerated(){
        let x=CGFloat(i%3)*216+114,y=CGFloat(i/3)*207+12
        let f=Double(frame%30)
        let o=frame<30 ? min(1,abs(f-19)/1.65) : 1
        let light=frame<30 ? 1 : 0.7+0.3*cos(f*Double.pi*(frame<60 ? 2:4)/30)
        let col=state.1.withAlphaComponent(light)
        for (size,top) in [(110.0,y+6),(20.0,y+134)] {
            m.icon(size:size,eyes:col,openness:o).draw(in:NSRect(x:x-size/2,y:top,width:size,height:size))
        }
        label(m.rawValue,x,y+165,16,.white)
    }
    label(state.0,330,426,13,state.1)
    c.unlockFocus()
    return c.cgImage(forProposedRect:nil,context:nil,hints:nil)!
}
let dest=CGImageDestinationCreateWithURL(folder.appendingPathComponent("Japanese-Masks.gif") as CFURL,"com.compuserve.gif" as CFString,90,nil)!
CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
for f in 0..<90 { autoreleasepool {
    let image=sheet(f)
    if f==0 {try! NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("Japanese-Masks.png"))}
    CGImageDestinationAddImage(dest,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.07]] as CFDictionary)
}}
precondition(CGImageDestinationFinalize(dest))
#endif
