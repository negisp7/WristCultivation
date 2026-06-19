//
//  Cultivation-Bridging-Header.h
//  Cultivation
//
//  微信 OpenSDK 通过 CocoaPods 接入的是 ObjC 静态库和头文件，
//  没有可供 Swift 直接 import 的 module，因此这里用桥接头暴露给 Swift。
//

#ifndef Cultivation_Bridging_Header_h
#define Cultivation_Bridging_Header_h

#import <WechatOpenSDK/WXApi.h>
#import <WechatOpenSDK/WXApiObject.h>

#endif /* Cultivation_Bridging_Header_h */
