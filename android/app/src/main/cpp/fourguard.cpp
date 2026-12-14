// libfourguard (Four 2.0): native APK signing-certificate check.
//
// certState(context): reads the signing certificate(s) of the running APK through PackageManager (JNI), hashes each
// one with SHA-256 here in C++ and compares it, in constant time, with the Four release certificate. The expected
// digest is never stored as one value (two masked halves). Returns 1 = signed by the Four key, 0 = re-signed
// (MT Manager / Lucky Patcher / APK editor), -1 = could not read (unknown; the Kotlin side stays on the safe path).
// ContentChannel refuses to build the content key when this says 0, so a re-signed copy cannot decrypt the
// bundled notes and exams.
//
// hookState(): 1 when Frida / Gum / Gadget is mapped into this process.
#include <jni.h>
#include <stdint.h>
#include <string.h>
#include <stdio.h>

namespace {

const uint8_t kA[32] = {0x84,0x20,0x5d,0xed,0x6e,0x4a,0x85,0xfc,0x97,0x81,0xb0,0xba,0xcd,0x1e,0x42,0x2b,0xe8,0x38,0x47,0x68,0x8b,0x33,0xea,0x6c,0x2b,0x16,0x99,0x1d,0xd2,0x50,0x62,0x46};
const uint8_t kB[32] = {0x73,0x28,0xe1,0x5e,0x17,0xcc,0x85,0x72,0x2b,0xe0,0x59,0x16,0xcf,0x84,0x7d,0x2a,0xe3,0x58,0x11,0xce,0x87,0x7c,0x35,0xe2,0x5b,0x10,0xc9,0x86,0x7f,0x34,0xed,0x5a};

struct Sha256 {
  uint32_t h[8];
};
const uint32_t K[64] = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01,
    0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08,
    0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2};
inline uint32_t ror(uint32_t x, int r) { return (x >> r) | (x << (32 - r)); }
void block(Sha256& s, const uint8_t* p) {
  uint32_t w[64];
  for (int i = 0; i < 16; i++) w[i] = (uint32_t)p[4 * i] << 24 | (uint32_t)p[4 * i + 1] << 16 | (uint32_t)p[4 * i + 2] << 8 | p[4 * i + 3];
  for (int i = 16; i < 64; i++) {
    uint32_t s0 = ror(w[i - 15], 7) ^ ror(w[i - 15], 18) ^ (w[i - 15] >> 3);
    uint32_t s1 = ror(w[i - 2], 17) ^ ror(w[i - 2], 19) ^ (w[i - 2] >> 10);
    w[i] = w[i - 16] + s0 + w[i - 7] + s1;
  }
  uint32_t a = s.h[0], b = s.h[1], c = s.h[2], d = s.h[3], e = s.h[4], f = s.h[5], g = s.h[6], h = s.h[7];
  for (int i = 0; i < 64; i++) {
    uint32_t S1 = ror(e, 6) ^ ror(e, 11) ^ ror(e, 25);
    uint32_t ch = (e & f) ^ (~e & g);
    uint32_t t1 = h + S1 + ch + K[i] + w[i];
    uint32_t S0 = ror(a, 2) ^ ror(a, 13) ^ ror(a, 22);
    uint32_t mj = (a & b) ^ (a & c) ^ (b & c);
    uint32_t t2 = S0 + mj;
    h = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
  }
  s.h[0] += a; s.h[1] += b; s.h[2] += c; s.h[3] += d; s.h[4] += e; s.h[5] += f; s.h[6] += g; s.h[7] += h;
}
void sha256(const uint8_t* data, size_t len, uint8_t out[32]) {
  Sha256 s;
  const uint32_t iv[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
  memcpy(s.h, iv, sizeof iv);
  size_t i = 0;
  for (; i + 64 <= len; i += 64) block(s, data + i);
  uint8_t tail[128];
  size_t rem = len - i;
  memcpy(tail, data + i, rem);
  tail[rem] = 0x80;
  size_t padded = (rem + 1 + 8 <= 64) ? 64 : 128;
  memset(tail + rem + 1, 0, padded - rem - 1);
  uint64_t bits = (uint64_t)len * 8;
  for (int j = 0; j < 8; j++) tail[padded - 1 - j] = (uint8_t)(bits >> (8 * j));
  block(s, tail);
  if (padded == 128) block(s, tail + 64);
  for (int j = 0; j < 8; j++) {
    out[4 * j] = s.h[j] >> 24; out[4 * j + 1] = s.h[j] >> 16; out[4 * j + 2] = s.h[j] >> 8; out[4 * j + 3] = s.h[j];
  }
}

bool clearExc(JNIEnv* env) {
  if (env->ExceptionCheck()) {
    env->ExceptionClear();
    return true;
  }
  return false;
}

int checkSignatures(JNIEnv* env, jobjectArray sigs) {
  if (sigs == nullptr) return -1;
  jsize n = env->GetArrayLength(sigs);
  if (n <= 0) return -1;
  jclass sigCls = env->FindClass("android/content/pm/Signature");
  if (clearExc(env) || sigCls == nullptr) return -1;
  jmethodID toBytes = env->GetMethodID(sigCls, "toByteArray", "()[B");
  if (clearExc(env) || toBytes == nullptr) return -1;
  int result = 0;
  for (jsize i = 0; i < n; i++) {
    jobject sig = env->GetObjectArrayElement(sigs, i);
    if (clearExc(env) || sig == nullptr) return -1;
    jbyteArray der = (jbyteArray)env->CallObjectMethod(sig, toBytes);
    if (clearExc(env) || der == nullptr) return -1;
    jsize len = env->GetArrayLength(der);
    jbyte* bytes = env->GetByteArrayElements(der, nullptr);
    if (bytes == nullptr) return -1;
    uint8_t dg[32];
    sha256((const uint8_t*)bytes, (size_t)len, dg);
    env->ReleaseByteArrayElements(der, bytes, JNI_ABORT);
    uint8_t diff = 0;
    for (int j = 0; j < 32; j++) diff |= (uint8_t)(dg[j] ^ kA[j] ^ kB[j]);
    if (diff == 0) result = 1;
    env->DeleteLocalRef(der);
    env->DeleteLocalRef(sig);
  }
  return result;
}

}  // namespace

extern "C" JNIEXPORT jint JNICALL Java_com_warsay_high_FourGuard_certState(JNIEnv* env, jclass, jobject ctx) {
  if (ctx == nullptr) return -1;
  jclass ctxCls = env->GetObjectClass(ctx);
  jmethodID getPm = env->GetMethodID(ctxCls, "getPackageManager", "()Landroid/content/pm/PackageManager;");
  jmethodID getPn = env->GetMethodID(ctxCls, "getPackageName", "()Ljava/lang/String;");
  if (clearExc(env) || getPm == nullptr || getPn == nullptr) return -1;
  jobject pm = env->CallObjectMethod(ctx, getPm);
  if (clearExc(env) || pm == nullptr) return -1;
  jobject pn = env->CallObjectMethod(ctx, getPn);
  if (clearExc(env) || pn == nullptr) return -1;
  jclass ver = env->FindClass("android/os/Build$VERSION");
  if (clearExc(env) || ver == nullptr) return -1;
  jfieldID sdkF = env->GetStaticFieldID(ver, "SDK_INT", "I");
  if (clearExc(env) || sdkF == nullptr) return -1;
  jint sdk = env->GetStaticIntField(ver, sdkF);
  jclass pmCls = env->GetObjectClass(pm);
  jmethodID getPi = env->GetMethodID(pmCls, "getPackageInfo", "(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;");
  if (clearExc(env) || getPi == nullptr) return -1;
  jclass piCls = env->FindClass("android/content/pm/PackageInfo");
  if (clearExc(env) || piCls == nullptr) return -1;
  if (sdk >= 28) {
    jobject pi = env->CallObjectMethod(pm, getPi, pn, (jint)0x08000000);
    if (clearExc(env) || pi == nullptr) return -1;
    jfieldID siF = env->GetFieldID(piCls, "signingInfo", "Landroid/content/pm/SigningInfo;");
    if (clearExc(env) || siF == nullptr) return -1;
    jobject si = env->GetObjectField(pi, siF);
    if (clearExc(env) || si == nullptr) return -1;
    jclass siCls = env->GetObjectClass(si);
    jmethodID signers = env->GetMethodID(siCls, "getApkContentsSigners", "()[Landroid/content/pm/Signature;");
    if (clearExc(env) || signers == nullptr) return -1;
    jobjectArray a = (jobjectArray)env->CallObjectMethod(si, signers);
    if (clearExc(env)) return -1;
    return checkSignatures(env, a);
  }
  jobject pi = env->CallObjectMethod(pm, getPi, pn, (jint)0x40);
  if (clearExc(env) || pi == nullptr) return -1;
  jfieldID sF = env->GetFieldID(piCls, "signatures", "[Landroid/content/pm/Signature;");
  if (clearExc(env) || sF == nullptr) return -1;
  jobjectArray a = (jobjectArray)env->GetObjectField(pi, sF);
  if (clearExc(env)) return -1;
  return checkSignatures(env, a);
}

extern "C" JNIEXPORT jint JNICALL Java_com_warsay_high_FourGuard_hookState(JNIEnv*, jclass) {
  FILE* f = fopen("/proc/self/maps", "r");
  if (f == nullptr) return -1;
  char line[512];
  int hit = 0;
  while (fgets(line, sizeof line, f) != nullptr) {
    if (strstr(line, "frida") != nullptr || strstr(line, "gum-js") != nullptr || strstr(line, "gadget") != nullptr ||
        strstr(line, "linjector") != nullptr) {
      hit = 1;
      break;
    }
  }
  fclose(f);
  return hit;
}
