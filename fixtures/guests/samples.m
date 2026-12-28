// links: CoreMedia CoreVideo
// Core Media's blocks of bytes, descriptions of films and sound, samples with their times, clocks.
#import <Foundation/Foundation.h>
#if __has_include(<CoreMedia/CoreMedia.h>)
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#include <stdio.h>
#include <string.h>
#else
extern int printf(const char *, ...);
extern void *memcpy(void *, const void *, unsigned long);
extern void *memset(void *, int, unsigned long);
extern void *malloc(unsigned long);
typedef const void *CMBlockBufferRef, *CMFormatDescriptionRef, *CMSampleBufferRef, *CMTimebaseRef, *CVPixelBufferRef;
typedef const void *CFTypeRef;
typedef struct { long long value; int timescale; unsigned flags; long long epoch; } CMTime;
typedef struct { CMTime duration, presentationTimeStamp, decodeTimeStamp; } CMSampleTimingInfo;
typedef struct { double mSampleRate; unsigned mFormatID, mFormatFlags, mBytesPerPacket, mFramesPerPacket, mBytesPerFrame, mChannelsPerFrame, mBitsPerChannel, mReserved; } AudioStreamBasicDescription;
typedef struct { unsigned mNumberChannels, mDataByteSize; void *mData; } AudioBuffer;
typedef struct { unsigned mNumberBuffers; AudioBuffer mBuffers[1]; } AudioBufferList;
typedef struct { long long mStartOffset; unsigned mVariableFramesInPacket, mDataByteSize; } AudioStreamPacketDescription;
extern const CMTime kCMTimeInvalid, kCMTimeZero;
CMTime CMTimeMake(long long, int);
int CMBlockBufferCreateWithMemoryBlock(const void *, void *, size_t, const void *, const void *, size_t, size_t, unsigned, CMBlockBufferRef *);
int CMBlockBufferCreateEmpty(const void *, unsigned, unsigned, CMBlockBufferRef *);
int CMBlockBufferCreateWithBufferReference(const void *, CMBlockBufferRef, size_t, size_t, unsigned, CMBlockBufferRef *);
int CMBlockBufferAppendBufferReference(CMBlockBufferRef, CMBlockBufferRef, size_t, size_t, unsigned);
int CMBlockBufferReplaceDataBytes(const void *, CMBlockBufferRef, size_t, size_t);
int CMBlockBufferFillDataBytes(char, CMBlockBufferRef, size_t, size_t);
int CMBlockBufferCopyDataBytes(CMBlockBufferRef, size_t, size_t, void *);
int CMBlockBufferGetDataPointer(CMBlockBufferRef, size_t, size_t *, size_t *, char **);
size_t CMBlockBufferGetDataLength(CMBlockBufferRef);
unsigned char CMBlockBufferIsEmpty(CMBlockBufferRef);
int CMFormatDescriptionCreate(const void *, unsigned, unsigned, const void *, CMFormatDescriptionRef *);
int CMVideoFormatDescriptionCreate(const void *, unsigned, int, int, const void *, CMFormatDescriptionRef *);
int CMVideoFormatDescriptionCreateForImageBuffer(const void *, CVPixelBufferRef, CMFormatDescriptionRef *);
unsigned char CMVideoFormatDescriptionMatchesImageBuffer(CMFormatDescriptionRef, CVPixelBufferRef);
int CMVideoFormatDescriptionCreateFromH264ParameterSets(const void *, size_t, const unsigned char *const *, const size_t *, int, CMFormatDescriptionRef *);
int CMVideoFormatDescriptionCreateFromHEVCParameterSets(const void *, size_t, const unsigned char *const *, const size_t *, int, const void *, CMFormatDescriptionRef *);
int CMVideoFormatDescriptionGetH264ParameterSetAtIndex(CMFormatDescriptionRef, size_t, const unsigned char **, size_t *, size_t *, int *);
int CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(CMFormatDescriptionRef, size_t, const unsigned char **, size_t *, size_t *, int *);
typedef struct { int width, height; } CMVideoDimensions;
CMVideoDimensions CMVideoFormatDescriptionGetDimensions(CMFormatDescriptionRef);
unsigned CMFormatDescriptionGetMediaType(CMFormatDescriptionRef), CMFormatDescriptionGetMediaSubType(CMFormatDescriptionRef);
const void *CMFormatDescriptionGetExtensions(CMFormatDescriptionRef), *CMFormatDescriptionGetExtension(CMFormatDescriptionRef, const void *);
unsigned char CMFormatDescriptionEqual(CMFormatDescriptionRef, CMFormatDescriptionRef);
int CMAudioFormatDescriptionCreate(const void *, const AudioStreamBasicDescription *, size_t, const void *, size_t, const void *, const void *, CMFormatDescriptionRef *);
const AudioStreamBasicDescription *CMAudioFormatDescriptionGetStreamBasicDescription(CMFormatDescriptionRef);
const void *CMAudioFormatDescriptionGetMagicCookie(CMFormatDescriptionRef, size_t *);
int CMSampleBufferCreate(const void *, CMBlockBufferRef, unsigned char, const void *, void *, CMFormatDescriptionRef, long, long, const CMSampleTimingInfo *, long, const size_t *, CMSampleBufferRef *);
int CMSampleBufferCreateReadyWithImageBuffer(const void *, CVPixelBufferRef, CMFormatDescriptionRef, const CMSampleTimingInfo *, CMSampleBufferRef *);
int CMAudioSampleBufferCreateReadyWithPacketDescriptions(const void *, CMBlockBufferRef, CMFormatDescriptionRef, long, CMTime, const AudioStreamPacketDescription *, CMSampleBufferRef *);
int CMSampleBufferCreateCopyWithNewTiming(const void *, CMSampleBufferRef, long, const CMSampleTimingInfo *, CMSampleBufferRef *);
int CMSampleBufferCopySampleBufferForRange(const void *, CMSampleBufferRef, struct { long a, b; }, CMSampleBufferRef *);
long CMSampleBufferGetNumSamples(CMSampleBufferRef);
CMTime CMSampleBufferGetDuration(CMSampleBufferRef), CMSampleBufferGetPresentationTimeStamp(CMSampleBufferRef), CMSampleBufferGetDecodeTimeStamp(CMSampleBufferRef), CMSampleBufferGetOutputPresentationTimeStamp(CMSampleBufferRef);
int CMSampleBufferSetOutputPresentationTimeStamp(CMSampleBufferRef, CMTime);
int CMSampleBufferGetSampleTimingInfo(CMSampleBufferRef, long, CMSampleTimingInfo *);
int CMSampleBufferGetSampleTimingInfoArray(CMSampleBufferRef, long, CMSampleTimingInfo *, long *);
size_t CMSampleBufferGetSampleSize(CMSampleBufferRef, long), CMSampleBufferGetTotalSampleSize(CMSampleBufferRef);
int CMSampleBufferGetSampleSizeArray(CMSampleBufferRef, long, size_t *, long *);
const void *CMSampleBufferGetSampleAttachmentsArray(CMSampleBufferRef, unsigned char);
CMBlockBufferRef CMSampleBufferGetDataBuffer(CMSampleBufferRef);
CVPixelBufferRef CMSampleBufferGetImageBuffer(CMSampleBufferRef);
CMFormatDescriptionRef CMSampleBufferGetFormatDescription(CMSampleBufferRef);
unsigned char CMSampleBufferDataIsReady(CMSampleBufferRef), CMSampleBufferIsValid(CMSampleBufferRef);
int CMSampleBufferMakeDataReady(CMSampleBufferRef), CMSampleBufferInvalidate(CMSampleBufferRef);
int CMSampleBufferCallForEachSample(CMSampleBufferRef, int (*)(CMSampleBufferRef, long, void *), void *);
int CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(CMSampleBufferRef, size_t *, AudioBufferList *, size_t, const void *, const void *, unsigned, CMBlockBufferRef *);
int CMSampleBufferCopyPCMDataIntoAudioBufferList(CMSampleBufferRef, int, int, AudioBufferList *);
void CMSetAttachment(const void *, const void *, const void *, unsigned);
const void *CMGetAttachment(const void *, const void *, unsigned *);
void CMPropagateAttachments(const void *, const void *);
const void *CMCopyDictionaryOfAttachments(const void *, const void *, unsigned);
int CVPixelBufferCreate(const void *, size_t, size_t, unsigned, const void *, CVPixelBufferRef *);
void CVBufferSetAttachment(CVPixelBufferRef, const void *, const void *, unsigned);
const void *CVBufferCopyAttachment(CVPixelBufferRef, const void *, unsigned *);
unsigned char CVBufferHasAttachment(CVPixelBufferRef, const void *);
void CVBufferRemoveAllAttachments(CVPixelBufferRef);
const void *CVColorPrimariesGetStringForIntegerCodePoint(int), *CVTransferFunctionGetStringForIntegerCodePoint(int), *CVYCbCrMatrixGetStringForIntegerCodePoint(int);
int CMTimebaseCreateWithSourceClock(const void *, const void *, CMTimebaseRef *);
const void *CMClockGetHostTimeClock(void);
int CMTimebaseSetTime(CMTimebaseRef, CMTime), CMTimebaseSetRate(CMTimebaseRef, double);
double CMTimebaseGetRate(CMTimebaseRef);
CMTime CMTimebaseGetTime(CMTimebaseRef);
extern NSString *const kCVImageBufferColorPrimariesKey, *const kCMSampleAttachmentKey_NotSync;
#endif

static void time_(const char *what, CMTime t) { printf("%s %lld/%d %u\n", what, t.value, t.timescale, t.flags); }
static void format(const char *what, CMFormatDescriptionRef d) {
    CMVideoDimensions s = CMVideoFormatDescriptionGetDimensions(d);
    unsigned m = CMFormatDescriptionGetMediaType(d), c = CMFormatDescriptionGetMediaSubType(d);
    printf("%s %c%c%c%c %c%c%c%c %d x %d\n", what, m >> 24, m >> 16, m >> 8, m, c >> 24, c >> 16, c >> 8, c, s.width, s.height);
}
static int each(CMSampleBufferRef s, long i, void *of) {
    char b[8] = {0}; CMBlockBufferCopyDataBytes(CMSampleBufferGetDataBuffer(s), 0, CMSampleBufferGetTotalSampleSize(s), b);
    printf("sample %ld: %zu bytes %s, ", i, CMSampleBufferGetTotalSampleSize(s), b); time_("shows", CMSampleBufferGetPresentationTimeStamp(s));
    return i == 1 ? 77 : 0;
}
static int ready(CMSampleBufferRef s, void *of) { printf("asked for data %s\n", (const char *)of); return 0; }

int main(void) { @autoreleasepool {
    // Blocks.
    char text[] = "abcdefghijklmnopqrstuvwxyz";
    CMBlockBufferRef a, b, c, e; size_t here, all; char *at; char out[64] = {0};
    printf("%d\n", CMBlockBufferCreateWithMemoryBlock(0, text, 26, kCFAllocatorNull, 0, 2, 10, 0, &a));
    printf("%d %d %d\n", CMBlockBufferCreateWithMemoryBlock(0, 0, 8, 0, 0, 0, 8, 1, &b), CMBlockBufferFillDataBytes('x', b, 0, 0), CMBlockBufferReplaceDataBytes("ZZ", b, 3, 2));
    printf("%d %zu\n", CMBlockBufferCreateWithBufferReference(0, a, 1, 3, 0, &c), CMBlockBufferGetDataLength(c));
    CMBlockBufferCreateEmpty(0, 4, 0, &e); printf("%d %zu\n", CMBlockBufferIsEmpty(e), CMBlockBufferGetDataLength(e));
    CMBlockBufferAppendBufferReference(e, a, 0, 0, 0); CMBlockBufferAppendBufferReference(e, b, 2, 4, 0);
    printf("%d %zu %d\n", CMBlockBufferCopyDataBytes(e, 0, 14, out), CMBlockBufferGetDataLength(e), CMBlockBufferIsEmpty(e)); printf("%s\n", out);
    printf("%d ", CMBlockBufferGetDataPointer(a, 3, &here, &all, &at)); printf("%zu %zu %.4s\n", here, all, at);
    printf("%d %d %d\n", CMBlockBufferCopyDataBytes(a, 5, 6, out), CMBlockBufferGetDataPointer(a, 10, 0, 0, &at), CMBlockBufferReplaceDataBytes("x", a, 10, 1));

    // Films by their parameters.
    static const unsigned char sps[] = {0x67,0x42,0xc0,0x1f,0xd9,0x00,0xb4,0x12,0x68,0x40,0x00,0x00,0x03,0x00,0x40,0x00,0x00,0x0c,0x03,0xc6,0x0c,0x92}, pps[] = {0x68,0xcb,0x83,0xcb,0x20};
    static const unsigned char hsps[] = {0x67,0x64,0x00,0x28,0xac,0xd9,0x40,0x78,0x02,0x27,0xe5,0xc0,0x44,0x00,0x00,0x03,0x00,0x04,0x00,0x00,0x03,0x00,0xf0,0x3c,0x60,0xc6,0x58}, hpps[] = {0x68,0xeb,0xe3,0xcb,0x22,0xc0};
    const unsigned char *sets[] = {sps, pps}, *high[] = {hsps, hpps}; size_t sizes[] = {sizeof sps, sizeof pps}, larger[] = {sizeof hsps, sizeof hpps};
    CMFormatDescriptionRef f = 0, g = 0, h = 0; int bytes = 0; size_t count = 0, n = 0; const unsigned char *set;
    printf("%d\n", CMVideoFormatDescriptionCreateFromH264ParameterSets(0, 2, sets, sizes, 4, &f)); format("film", f);
    printf("%s\n", [[[(id)CMFormatDescriptionGetExtension(f, (const void *)@"SampleDescriptionExtensionAtoms") objectForKey:@"avcC"] description] UTF8String]);
    printf("%d ", CMVideoFormatDescriptionGetH264ParameterSetAtIndex(f, 1, &set, &n, &count, &bytes)); printf("%zu of %zu, %d, %02x %02x\n", n, count, bytes, set[0], set[1]);
    printf("%d\n", CMVideoFormatDescriptionCreateFromH264ParameterSets(0, 2, high, larger, 2, &g)); format("film", g);
    printf("same %d %d\n", CMFormatDescriptionEqual(f, f), CMFormatDescriptionEqual(f, g));
    static const unsigned char vps[] = {0x40,0x01,0x0c,0x01,0xff,0xff,0x01,0x60,0x00,0x00,0x03,0x00,0x90,0x00,0x00,0x03,0x00,0x00,0x03,0x00,0x5d,0x95,0x98,0x09};
    static const unsigned char s5[] = {0x42,0x01,0x01,0x01,0x60,0x00,0x00,0x03,0x00,0x90,0x00,0x00,0x03,0x00,0x00,0x03,0x00,0x5d,0xa0,0x02,0x80,0x80,0x2d,0x16,0x59,0x59,0xa4,0x93,0x2b,0xc0,0x5a,0x02,0x00,0x00,0x03,0x00,0x02,0x00,0x00,0x03,0x00,0x3c,0x10}, p5[] = {0x44,0x01,0xc1,0x72,0xb4,0x62,0x40};
    const unsigned char *five[] = {vps, s5, p5}; size_t fives[] = {sizeof vps, sizeof s5, sizeof p5};
    printf("%d\n", CMVideoFormatDescriptionCreateFromHEVCParameterSets(0, 3, five, fives, 4, 0, &h)); format("film", h);
    printf("%s\n", [[[(id)CMFormatDescriptionGetExtension(h, (const void *)@"SampleDescriptionExtensionAtoms") objectForKey:@"hvcC"] description] UTF8String]);
    printf("%d ", CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(h, 2, &set, &n, &count, &bytes)); printf("%zu of %zu, %d, %02x %02x\n", n, count, bytes, set[0], set[1]);

    // Samples.
    CMSampleTimingInfo t = { CMTimeMake(1, 30), CMTimeMake(100, 600), kCMTimeInvalid }, each3[3] = { { CMTimeMake(20, 600), CMTimeMake(40, 600), CMTimeMake(0, 600) }, { CMTimeMake(20, 600), CMTimeMake(20, 600), CMTimeMake(10, 600) }, { CMTimeMake(20, 600), CMTimeMake(60, 600), CMTimeMake(20, 600) } };
    size_t three[] = {3, 2, 5}; CMSampleBufferRef s, p, q; long many;
    printf("%d\n", CMSampleBufferCreate(0, a, 1, 0, 0, f, 3, 3, each3, 3, three, &s));
    printf("%ld, %zu %zu %zu, %d %d\n", CMSampleBufferGetNumSamples(s), CMSampleBufferGetTotalSampleSize(s), CMSampleBufferGetSampleSize(s, 1), CMSampleBufferGetSampleSize(s, 3), CMSampleBufferDataIsReady(s), CMSampleBufferIsValid(s));
    time_("shows", CMSampleBufferGetPresentationTimeStamp(s)); time_("decodes", CMSampleBufferGetDecodeTimeStamp(s)); time_("lasts", CMSampleBufferGetDuration(s));
    printf("%d\n", CMSampleBufferCallForEachSample(s, each, 0));
    printf("%d %d\n", CMSampleBufferGetSampleTimingInfo(s, 2, &t), CMSampleBufferGetSampleTimingInfo(s, 3, &t)); time_("third", t.presentationTimeStamp);
    t.presentationTimeStamp = CMTimeMake(100, 600); t.duration = CMTimeMake(1, 30); t.decodeTimeStamp = kCMTimeInvalid;
    printf("%d\n", CMSampleBufferCreateCopyWithNewTiming(0, s, 1, &t, &p)); time_("shows", CMSampleBufferGetPresentationTimeStamp(p)); time_("decodes", CMSampleBufferGetDecodeTimeStamp(p)); time_("lasts", CMSampleBufferGetDuration(p));
    CMSampleBufferGetSampleTimingInfo(p, 2, &t); time_("third", t.presentationTimeStamp);
    printf("%d %ld\n", CMSampleBufferGetSampleTimingInfoArray(p, 0, 0, &many), many); printf("%d %ld\n", CMSampleBufferGetSampleSizeArray(p, 0, 0, &many), many);
    CMSampleBufferSetOutputPresentationTimeStamp(p, CMTimeMake(7, 1)); time_("out", CMSampleBufferGetOutputPresentationTimeStamp(p)); time_("shows", CMSampleBufferGetPresentationTimeStamp(p));
    NSArray *notes = (id)CMSampleBufferGetSampleAttachmentsArray(s, 0); printf("%d ", notes == nil); notes = (id)CMSampleBufferGetSampleAttachmentsArray(s, 1); printf("%lu\n", (unsigned long)[notes count]);
    [[notes objectAtIndex:0] setObject:@YES forKey:(id)kCMSampleAttachmentKey_NotSync]; printf("%s\n", [[(id)CMSampleBufferGetSampleAttachmentsArray(s, 0) description] UTF8String]);
    size_t two = 5; CMSampleBufferCreate(0, a, 0, (void *)ready, "late", f, 2, 0, 0, 1, &two, &q); printf("%d %d %d %zu\n", CMSampleBufferDataIsReady(q), CMSampleBufferMakeDataReady(q), CMSampleBufferDataIsReady(q), CMSampleBufferGetTotalSampleSize(q)); time_("lasts", CMSampleBufferGetDuration(q));
    printf("%d %d\n", CMSampleBufferInvalidate(q), CMSampleBufferIsValid(q));

    // Sound.
    AudioStreamBasicDescription pcm = { 48000, 'lpcm', 9 | 32, 4, 1, 4, 2, 32, 0 }, aac = { 44100, 'aac ', 0, 0, 1024, 0, 2, 0, 0 }; CMFormatDescriptionRef w, v;
    printf("%d ", CMAudioFormatDescriptionCreate(0, &pcm, 0, 0, 0, 0, 0, &w)); printf("%d\n", CMAudioFormatDescriptionCreate(0, &aac, 0, 0, 4, "cook", 0, &v));
    printf("%.0f %u, %.*s %zu\n", CMAudioFormatDescriptionGetStreamBasicDescription(w)->mSampleRate, CMAudioFormatDescriptionGetStreamBasicDescription(v)->mFramesPerPacket, 4, (const char *)CMAudioFormatDescriptionGetMagicCookie(v, &n), n);
    float wave[8] = {0, 1, 2, 3, 10, 11, 12, 13}; CMBlockBufferRef sound, held; CMBlockBufferCreateWithMemoryBlock(0, wave, 32, kCFAllocatorNull, 0, 0, 32, 0, &sound);
    CMSampleBufferRef heard; printf("%d\n", CMAudioSampleBufferCreateReadyWithPacketDescriptions(0, sound, w, 4, CMTimeMake(480, 48000), 0, &heard)); time_("lasts", CMSampleBufferGetDuration(heard)); printf("%zu %zu\n", CMSampleBufferGetSampleSize(heard, 0), CMSampleBufferGetTotalSampleSize(heard));
    struct { unsigned n, pad; AudioBuffer b[2]; } two2; printf("%d ", CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(heard, &n, 0, 0, 0, 0, 0, 0)); printf("%zu\n", n);
    printf("%d ", CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(heard, 0, (void *)&two2, sizeof two2, 0, 0, 0, &held)); printf("%u: %u %u %.0f %u %u %.0f\n", two2.n, two2.b[0].mNumberChannels, two2.b[0].mDataByteSize, ((float *)two2.b[0].mData)[1], two2.b[1].mNumberChannels, two2.b[1].mDataByteSize, ((float *)two2.b[1].mData)[1]);
    float left[2] = {0}, right[2] = {0}; two2.b[0].mData = left; two2.b[1].mData = right; two2.b[0].mDataByteSize = two2.b[1].mDataByteSize = 8;
    printf("%d ", CMSampleBufferCopyPCMDataIntoAudioBufferList(heard, 2, 2, (void *)&two2)); printf("%.0f %.0f %.0f %.0f\n", left[0], left[1], right[0], right[1]);
    AudioStreamPacketDescription packs[2] = { {0, 0, 6}, {6, 0, 4} }; CMAudioSampleBufferCreateReadyWithPacketDescriptions(0, a, v, 2, kCMTimeZero, packs, &q); time_("lasts", CMSampleBufferGetDuration(q)); printf("%zu %zu\n", CMSampleBufferGetSampleSize(q, 1), CMSampleBufferGetTotalSampleSize(q));

    // Pictures.
    CVPixelBufferRef px, py; CVPixelBufferCreate(0, 8, 4, 'BGRA', 0, &px); CVPixelBufferCreate(0, 8, 5, 'BGRA', 0, &py); CMFormatDescriptionRef pf;
    CVBufferSetAttachment(px, (void *)kCVImageBufferColorPrimariesKey, @"P3_D65", 1); CVBufferSetAttachment(px, (void *)@"mine", @"no", 0);
    printf("%d %d %d\n", CMVideoFormatDescriptionCreateForImageBuffer(0, px, &pf), CMVideoFormatDescriptionMatchesImageBuffer(pf, px), CMVideoFormatDescriptionMatchesImageBuffer(pf, py)); format("picture", pf);
    printf("%s\n", [[(id)CMFormatDescriptionGetExtension(pf, (void *)kCVImageBufferColorPrimariesKey) description] UTF8String]);
    unsigned mode = 9; NSString *kept = (id)CVBufferCopyAttachment(px, (void *)@"mine", &mode); printf("%s %u, %d %d\n", [kept UTF8String], mode, CVBufferHasAttachment(px, (void *)kCVImageBufferColorPrimariesKey), CVBufferHasAttachment(px, (void *)@"other"));
    CMPropagateAttachments(px, py); printf("%d %d\n", CVBufferHasAttachment(py, (void *)kCVImageBufferColorPrimariesKey), CVBufferHasAttachment(py, (void *)@"mine")); CVBufferRemoveAllAttachments(py); printf("%d\n", CVBufferHasAttachment(py, (void *)kCVImageBufferColorPrimariesKey));
    t.duration = kCMTimeInvalid; t.presentationTimeStamp = CMTimeMake(5, 10); printf("%d ", CMSampleBufferCreateReadyWithImageBuffer(0, px, pf, &t, &q)); printf("%d %ld %zu %d\n", CMSampleBufferGetImageBuffer(q) == px, CMSampleBufferGetNumSamples(q), CMSampleBufferGetTotalSampleSize(q), CMSampleBufferGetDataBuffer(q) == 0); time_("lasts", CMSampleBufferGetDuration(q)); time_("shows", CMSampleBufferGetPresentationTimeStamp(q));
    printf("%d\n", CMSampleBufferCreateReadyWithImageBuffer(0, py, pf, &t, &q));
    CMSetAttachment(s, (void *)@"k", @"v", 1); printf("%s %d\n", [(id)CMGetAttachment(s, (void *)@"k", &mode) UTF8String], mode); printf("%s\n", [[(id)CMCopyDictionaryOfAttachments(0, s, 1) description] UTF8String]); printf("%d\n", CMCopyDictionaryOfAttachments(0, s, 0) == 0);
    for (int i = 0; i < 24; i++) { const char *x = [(id)CVColorPrimariesGetStringForIntegerCodePoint(i) UTF8String], *y = [(id)CVTransferFunctionGetStringForIntegerCodePoint(i) UTF8String], *z = [(id)CVYCbCrMatrixGetStringForIntegerCodePoint(i) UTF8String]; printf("%d %s %s %s\n", i, x ? x : "-", y ? y : "-", z ? z : "-"); }

    // A clock that stands.
    CMTimebaseRef clock; printf("%d ", CMTimebaseCreateWithSourceClock(0, CMClockGetHostTimeClock(), &clock)); printf("%.1f\n", CMTimebaseGetRate(clock)); time_("time", CMTimebaseGetTime(clock));
    CMTimebaseSetTime(clock, CMTimeMake(90, 30)); time_("time", CMTimebaseGetTime(clock)); CMTimebaseSetRate(clock, 2); printf("%.1f %d\n", CMTimebaseGetRate(clock), CMTimebaseGetTime(clock).value > 0);
} return 0; }
