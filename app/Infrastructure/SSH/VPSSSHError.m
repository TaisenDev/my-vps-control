#import "VPSSSHError.h"
#import "VPSSSHClient.h"

NSInteger const VPSSSHHostKeyNotTrustedError = 1101;
NSString * const VPSSSHHostKeyLineUserInfoKey = @"VPSSSHHostKeyLine";
NSString * const VPSSSHHostKeyFingerprintUserInfoKey = @"VPSSSHHostKeyFingerprint";

NSString * const VPSSSHErrorDomain = @"com.taisendev.myvpscontrol.ssh";


NSError *VPSMakeError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:VPSSSHErrorDomain code:code userInfo:@{NSLocalizedDescriptionKey:message ?: @"Error de conexión SSH."}];
}
