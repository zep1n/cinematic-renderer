#include <vector>
#import <Foundation/Foundation.h>
#import <CoreText/CoreText.h>
#import <CoreGraphics/CoreGraphics.h>
void type(CGContextRef c,NSString *caption,NSString *face,double size,double x,double y,bool color){
    CTFontRef font=CTFontCreateWithName((__bridge CFStringRef)face,size,nullptr);
    NSDictionary *attr=@{(__bridge NSString*) kCTFontAttributeName:(__bridge id)font,
        (__bridge NSString*)kCTForegroundColorFromContextAttributeName:@YES};
    NSAttributedString *label=[[NSAttributedString alloc] initWithString:caption attributes:attr];
    CTLineRef ln=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)label);
    CGRect r=CTLineGetBoundsWithOptions(ln,kCTLineBoundsUseGlyphPathBounds);
    if(color)CGContextSetRGBFillColor(c,1,.582,.288,1);
    else CGContextSetRGBFillColor(c,.972,.98,.99,1);
    CGContextSetTextPosition(c,x-CGRectGetMidX(r),y-CGRectGetMidY(r));CTLineDraw(ln,c);
    CFRelease(ln); CFRelease(font);
}

void caption(std::vector<uint8_t>& out,int w,float t){
    const int h=w*9/16;
    const double unit=w/1920.;
    double x[]={0,.244,.419,.593,1.};
    double slope=.204;
    CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c=CGBitmapContextCreate(out.data(),w,h,8,4*w,space,uint32_t(kCGImageAlphaNoneSkipLast)|uint32_t(kCGBitmapByteOrder32Big));
    CGContextScaleCTM(c,unit,unit);
    NSArray *text=@[@"三维线框",@"白模光影",@"车漆材质",@"雨夜成片"];
    if(t<1.96){
        double yy=76.;
        for(int j=0;j<4;j++){
            double left=j?1920*x[j]-(540-yy)*slope:0;
            double right=j==3?1920:1920*x[j+1]-(540-yy)*slope;
            double wd=j<2?235:270;
            double start=(left+right-wd)*.5;
            float q=ease(.035+.035*j,.18+.035*j,t)*(1.-ease(1.41-.095*j,1.68-.095*j,t));
            if(q<.001)continue;
            CGContextSaveGState(c);
            CGContextSetAlpha(c,q);
            CGContextTranslateCTM(c,0,-12*(1.-q));
            CGPathRef box=CGPathCreateWithRoundedRect(CGRectMake(start,yy-34,wd,68),6,6,0);
            CGContextSetRGBFillColor(c,.016,.039,.065,.85);
            CGContextAddPath(c,box);CGContextFillPath(c); CGPathRelease(box);
            type(c,[NSString stringWithFormat:@"%02d",j+3],@"Menlo-Bold",25,start+40,yy,true);
            CGContextSetLineWidth(c,1.6);CGContextSetRGBStrokeColor(c,.78,.84,.87,.59);
            CGContextMoveToPoint(c,start+69,yy-16);CGContextAddLineToPoint(c,start+77,yy+16);CGContextStrokePath(c);
            type(c,text[j],@"PingFangSC-Medium",29,start+(wd+69)*.5,yy,false);
            CGContextRestoreGState(c);
        }
    }
    CGContextRelease(c);CGColorSpaceRelease(space);
}
