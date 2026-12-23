// Opens, closes and turns the iPhone Duo simulator, because simctl has no command for it.
// Runs inside the simulator: xcrun simctl spawn <id> hinge <angle 0-180> <portrait|landscape-left>
// It sends the same event as the hinge slider in Xcode's Device Hub (method published by artemnovichkov/hinge).
#import <Foundation/Foundation.h>
#import <mach/mach_time.h>

typedef struct __IOHIDEvent *IOHIDEventRef;
typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreateWithType(CFAllocatorRef, int, CFDictionaryRef);
extern void IOHIDEventSystemClientDispatchEvent(IOHIDEventSystemClientRef, IOHIDEventRef);
extern CFDataRef IOCFSerialize(CFTypeRef, CFOptionFlags);
extern IOHIDEventRef IOHIDEventCreateVendorDefinedEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, const uint8_t *, CFIndex, uint32_t);

static void send(IOHIDEventSystemClientRef client, NSString *source, NSString *type, id value) {
    for (NSString *provider in @[@"com.apple.Virtualization.VirtualMachines", @"com.apple.Virtualization"]) {
        NSDictionary *message = @{@"provider": provider, @"source": source, @"type": type, @"value": value};
        NSData *data = CFBridgingRelease(IOCFSerialize((__bridge CFTypeRef)message, 1));
        IOHIDEventRef event = IOHIDEventCreateVendorDefinedEvent(NULL, mach_absolute_time(), 0xFF61, 0x5B, 0, data.bytes, data.length, 0);
        IOHIDEventSystemClientDispatchEvent(client, event);
        CFRelease(event);
    }
}

int main(int count, const char **words) {
    @autoreleasepool {
        if (count != 3) return 64;
        IOHIDEventSystemClientRef client = IOHIDEventSystemClientCreateWithType(NULL, 4, NULL);
        if (!client) return 1;
        send(client, @"orientation-picker-control", @"enum", @(words[2]));
        usleep(500000);
        send(client, @"hinge-slider-control", @"range", @(atof(words[1])));
        usleep(500000);
        CFRelease(client);
    }
    return 0;
}
