// links: Security CarPlay MediaPlayer GameController
// Keys of the Security framework, a certificate, small classes of many frameworks. The secrets are made anew each time, so
// only what must be true of them is printed.
#import <Foundation/Foundation.h>
#if __has_include(<Security/Security.h>)
#import <Security/Security.h>
#import <CommonCrypto/CommonCrypto.h>
#else
typedef struct __K *SecKeyRef; typedef struct __E *CFErrorRef; typedef CFStringRef SecKeyAlgorithm; typedef int OSStatus;
extern CFStringRef kSecAttrKeyType, kSecAttrKeyTypeRSA, kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits, kSecAttrKeyClass, kSecAttrKeyClassPublic, kSecAttrIsPermanent, kSecAttrApplicationTag, kSecPrivateKeyAttrs, kSecClass, kSecClassKey, kSecReturnRef, kSecMatchLimit;
extern SecKeyAlgorithm kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256, kSecKeyAlgorithmRSASignatureMessagePSSSHA256, kSecKeyAlgorithmRSAEncryptionOAEPSHA256, kSecKeyAlgorithmRSAEncryptionPKCS1, kSecKeyAlgorithmECDSASignatureMessageX962SHA256, kSecKeyAlgorithmECDHKeyExchangeStandard;
SecKeyRef SecKeyCreateRandomKey(CFDictionaryRef, CFErrorRef *), SecKeyCopyPublicKey(SecKeyRef), SecKeyCreateWithData(CFDataRef, CFDictionaryRef, CFErrorRef *); CFDataRef SecKeyCopyExternalRepresentation(SecKeyRef, CFErrorRef *), SecKeyCreateSignature(SecKeyRef, SecKeyAlgorithm, CFDataRef, CFErrorRef *), SecKeyCreateEncryptedData(SecKeyRef, SecKeyAlgorithm, CFDataRef, CFErrorRef *), SecKeyCreateDecryptedData(SecKeyRef, SecKeyAlgorithm, CFDataRef, CFErrorRef *), SecKeyCopyKeyExchangeResult(SecKeyRef, SecKeyAlgorithm, SecKeyRef, CFDictionaryRef, CFErrorRef *);
unsigned char SecKeyVerifySignature(SecKeyRef, SecKeyAlgorithm, CFDataRef, CFDataRef, CFErrorRef *), SecKeyIsAlgorithmSupported(SecKeyRef, long, SecKeyAlgorithm); size_t SecKeyGetBlockSize(SecKeyRef); OSStatus SecItemCopyMatching(CFDictionaryRef, CFTypeRef *), SecItemDelete(CFDictionaryRef); unsigned char *CC_MD4(const void *, unsigned, unsigned char *);
extern int printf(const char *, ...);
#endif
#define D(x) ((__bridge CFDataRef)(x))
#define A(x) ((__bridge CFDictionaryRef)(x))
#define K(x) ((__bridge id)(x))
static void pair(CFStringRef type, int bits, SecKeyAlgorithm sign, SecKeyAlgorithm shut) {
    SecKeyRef k = SecKeyCreateRandomKey(A((@{K(kSecAttrKeyType): K(type), K(kSecAttrKeySizeInBits): @(bits)})), NULL), p = SecKeyCopyPublicKey(k);
    NSData *m = [@"a message" dataUsingEncoding:NSUTF8StringEncoding], *n = [@"another" dataUsingEncoding:NSUTF8StringEncoding], *s = K(SecKeyCreateSignature(k, sign, D(m), NULL));
    printf("%d: block %zu, signs %d %d %d\n", bits, SecKeyGetBlockSize(k), s.length > 0, SecKeyVerifySignature(p, sign, D(m), D(s), NULL), SecKeyVerifySignature(p, sign, D(n), D(s), NULL));
    printf("may sign %d %d, public cannot %d\n", SecKeyIsAlgorithmSupported(k, 0, sign), SecKeyIsAlgorithmSupported(p, 1, sign), SecKeyCreateSignature(p, sign, D(m), NULL) == NULL);
    if (shut) { NSData *c = K(SecKeyCreateEncryptedData(p, shut, D(m), NULL)); NSData *o = K(SecKeyCreateDecryptedData(k, shut, D(c), NULL)); printf("shut %lu, open again %d\n", (unsigned long)c.length, [o isEqual:m]); }
    NSData *b = K(SecKeyCopyExternalRepresentation(p, NULL)); SecKeyRef q = SecKeyCreateWithData(D(b), A((@{K(kSecAttrKeyType): K(type), K(kSecAttrKeyClass): K(kSecAttrKeyClassPublic)})), NULL);
    printf("from bytes: %d %d\n", q != NULL && [K(SecKeyCopyExternalRepresentation(q, NULL)) isEqual:b], SecKeyVerifySignature(q, sign, D(m), D(s), NULL));
}
int main(void) { @autoreleasepool {
    pair(kSecAttrKeyTypeRSA, 1024, kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256, kSecKeyAlgorithmRSAEncryptionOAEPSHA256);
    pair(kSecAttrKeyTypeRSA, 1024, kSecKeyAlgorithmRSASignatureMessagePSSSHA256, kSecKeyAlgorithmRSAEncryptionPKCS1);
    pair(kSecAttrKeyTypeECSECPrimeRandom, 256, kSecKeyAlgorithmECDSASignatureMessageX962SHA256, NULL);
    pair(kSecAttrKeyTypeECSECPrimeRandom, 384, kSecKeyAlgorithmECDSASignatureMessageX962SHA256, NULL);
    NSDictionary *ec = @{K(kSecAttrKeyType): K(kSecAttrKeyTypeECSECPrimeRandom), K(kSecAttrKeySizeInBits): @256}; SecKeyRef a = SecKeyCreateRandomKey(A(ec), NULL), b = SecKeyCreateRandomKey(A(ec), NULL);
    NSData *x = K(SecKeyCopyKeyExchangeResult(a, kSecKeyAlgorithmECDHKeyExchangeStandard, SecKeyCopyPublicKey(b), A(@{}), NULL)), *y = K(SecKeyCopyKeyExchangeResult(b, kSecKeyAlgorithmECDHKeyExchangeStandard, SecKeyCopyPublicKey(a), A(@{}), NULL)); printf("the same secret: %lu %d\n", (unsigned long)x.length, [x isEqual:y]);
    CFErrorRef e = NULL; SecKeyRef bad = SecKeyCreateWithData(D([NSData dataWithBytes:"no" length:2]), A((@{K(kSecAttrKeyType): K(kSecAttrKeyTypeRSA), K(kSecAttrKeyClass): K(kSecAttrKeyClassPublic)})), &e); printf("bad %d %ld\n", bad == NULL, (long)[(__bridge NSError *)e code]);
    unsigned char h[16]; CC_MD4("abc", 3, h); for (int i = 0; i < 16; i++) printf("%02x", h[i]); printf("\n");
    Class list = NSClassFromString(@"CPListTemplate"); id t = [[list alloc] performSelector:NSSelectorFromString(@"initWithTitle:sections:") withObject:@"Music" withObject:@[]]; printf("%s %lu\n", [[t valueForKey:@"title"] UTF8String], (unsigned long)[[t valueForKey:@"sections"] count]);
} return 0; }
