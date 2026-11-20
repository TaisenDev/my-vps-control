#import "VPSProfile.h"

NSString *VPSProfileString(id value) {
    if (![value isKindOfClass:[NSString class]]) return @"";
    return [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

NSString *VPSProfileName(NSDictionary *profile) {
    NSString *name = VPSProfileString(profile[@"name"]);
    if (name.length) return name;
    NSString *host = VPSProfileString(profile[@"host"]);
    return host.length ? host : @"Servidor";
}

NSString *VPSProfileGroup(NSDictionary *profile) {
    NSString *group = VPSProfileString(profile[@"group"]);
    return group.length ? group : @"Sin grupo";
}

NSString *VPSProfilePort(NSDictionary *profile) {
    NSString *port = VPSProfileString(profile[@"port"]);
    return port.length ? port : @"22";
}

NSString *VPSProfileAddress(NSDictionary *profile) {
    NSString *host = VPSProfileString(profile[@"host"]);
    if ([host containsString:@":"]) host = [NSString stringWithFormat:@"[%@]", host];
    return [NSString stringWithFormat:@"%@@%@:%@", VPSProfileString(profile[@"username"]), host, VPSProfilePort(profile)];
}

BOOL VPSProfileHasHostPin(NSDictionary *profile) {
    return VPSProfileString(profile[@"hostKeyLine"]).length > 0
        && VPSProfileString(profile[@"hostKeyFingerprint"]).length > 0
        && [profile[@"hostKeyHost"] isEqual:VPSProfileString(profile[@"host"])]
        && [profile[@"hostKeyPort"] isEqual:VPSProfilePort(profile)];
}

BOOL VPSProfileConnectionIsValid(NSDictionary *profile) {
    NSString *host = VPSProfileString(profile[@"host"]);
    NSString *user = VPSProfileString(profile[@"username"]);
    NSString *port = VPSProfilePort(profile);
    NSCharacterSet *invalidHost = [NSCharacterSet characterSetWithCharactersInString:@" \t\r\n/@[]"];
    NSCharacterSet *invalidUser = [NSCharacterSet characterSetWithCharactersInString:@" \t\r\n/@:"];
    NSCharacterSet *invalidPort = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    return host.length && ![host hasPrefix:@"-"] && [host rangeOfCharacterFromSet:invalidHost].location == NSNotFound
        && user.length && ![user hasPrefix:@"-"] && [user rangeOfCharacterFromSet:invalidUser].location == NSNotFound
        && port.length <= 5 && [port rangeOfCharacterFromSet:invalidPort].location == NSNotFound
        && port.integerValue >= 1 && port.integerValue <= 65535;
}

NSDictionary *VPSProfileConnectionIdentity(NSDictionary *profile) {
    return @{
        @"host": VPSProfileString(profile[@"host"]),
        @"port": VPSProfilePort(profile),
        @"username": VPSProfileString(profile[@"username"]),
        @"keyID": VPSProfileString(profile[@"keyID"]),
        @"fingerprint": VPSProfileString(profile[@"hostKeyFingerprint"])
    };
}
