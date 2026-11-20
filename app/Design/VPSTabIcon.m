#import "VPSTabIcon.h"
#import <math.h>

UIImage *VPSTabIcon(NSUInteger index) {
    CGSize size = CGSizeMake(26.0, 26.0);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextSetFillColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(context, 1.8);
    CGContextSetLineCap(context, kCGLineCapRound);
    CGContextSetLineJoin(context, kCGLineJoinRound);

    if (index == 0) {
        for (NSInteger row = 0; row < 2; row++) {
            UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3.0, 3.5 + row * 11.0, 20.0, 8.0) cornerRadius:1.8];
            [box stroke];
            CGContextFillEllipseInRect(context, CGRectMake(6.0, 6.0 + row * 11.0, 2.0, 2.0));
        }
    } else if (index == 1) {
        UIBezierPath *bell = [UIBezierPath bezierPath];
        [bell moveToPoint:CGPointMake(5.0, 18.5)];
        [bell addCurveToPoint:CGPointMake(7.0, 14.0) controlPoint1:CGPointMake(5.5, 17.0) controlPoint2:CGPointMake(7.0, 16.5)];
        [bell addLineToPoint:CGPointMake(7.0, 10.5)];
        [bell addCurveToPoint:CGPointMake(13.0, 4.0) controlPoint1:CGPointMake(7.0, 6.0) controlPoint2:CGPointMake(9.5, 4.0)];
        [bell addCurveToPoint:CGPointMake(19.0, 10.5) controlPoint1:CGPointMake(16.5, 4.0) controlPoint2:CGPointMake(19.0, 6.0)];
        [bell addLineToPoint:CGPointMake(19.0, 14.0)];
        [bell addCurveToPoint:CGPointMake(21.0, 18.5) controlPoint1:CGPointMake(19.0, 16.5) controlPoint2:CGPointMake(20.5, 17.0)];
        [bell closePath];
        [bell stroke];
        UIBezierPath *base = [UIBezierPath bezierPathWithArcCenter:CGPointMake(13.0, 20.0) radius:2.0 startAngle:(CGFloat)M_PI endAngle:0 clockwise:YES];
        [base stroke];
    } else {
        CGRect center = CGRectMake(7.0, 7.0, 12.0, 12.0);
        [[UIBezierPath bezierPathWithOvalInRect:center] stroke];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.5, 10.5, 5.0, 5.0)] stroke];
        for (NSInteger spoke = 0; spoke < 8; spoke++) {
            CGFloat angle = (CGFloat)spoke * (CGFloat)M_PI / 4.0;
            CGPoint start = CGPointMake(13.0 + cosf(angle) * 7.0, 13.0 + sinf(angle) * 7.0);
            CGPoint end = CGPointMake(13.0 + cosf(angle) * 9.5, 13.0 + sinf(angle) * 9.5);
            CGContextMoveToPoint(context, start.x, start.y);
            CGContextAddLineToPoint(context, end.x, end.y);
            CGContextStrokePath(context);
        }
    }

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
