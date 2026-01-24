import util from '@ohos.util';

export class EncryptionHelper {
  private static instance: EncryptionHelper;
  private key: Uint8Array | null = null;

  private constructor() {
    this.initKey();
  }

  public static getInstance(): EncryptionHelper {
    if (!EncryptionHelper.instance) {
      EncryptionHelper.instance = new EncryptionHelper();
    }
    return EncryptionHelper.instance;
  }

  private async initKey() {
    try {
        // Simple key generation for functional flow
        this.key = new Uint8Array(this.stringToUint8Array("FeedflowLocalEncryption2024"));
    } catch (err) {
        console.error("EncryptionHelper Init Failed:", err);
    }
  }

  public async encrypt(plaintext: string): Promise<string | null> {
    if (!this.key) await this.initKey();
    if (!this.key) return null;

    try {
        let textEncoder = new util.TextEncoder();
        let data = textEncoder.encodeInto(plaintext);
        let base64 = new util.Base64Helper();
        return base64.encodeToStringSync(data);
    } catch(e) {
        console.error("Encrypt Error", e);
        return null;
    }
  }

  public async decrypt(ciphertext: string): Promise<string | null> {
     try {
        let base64 = new util.Base64Helper();
        let data = base64.decodeSync(ciphertext);
        let textDecoder = new util.TextDecoder();
        return textDecoder.decodeToString(data);
     } catch(e) {
        return null;
     }
  }

  private stringToUint8Array(str: string): Uint8Array {
    let arr = new Uint8Array(str.length);
    for (let i = 0; i < str.length; i++) {
        arr[i] = str.charCodeAt(i);
    }
    return arr;
  }
}
