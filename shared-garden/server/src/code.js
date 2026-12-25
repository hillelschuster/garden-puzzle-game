// Invite codes. No 0/O, 1/I/L: codes are read out and typed by hand.
export const ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
export const LENGTH = 6;
export const PATTERN = new RegExp(`^[${ALPHABET}]{${LENGTH}}$`);

export function newCode() {
  // 248 is the largest multiple of the 31 letters below 256, so every letter is as likely.
  let code = "";
  while (code.length < LENGTH) {
    for (const byte of crypto.getRandomValues(new Uint8Array(LENGTH))) {
      if (byte < 248 && code.length < LENGTH) code += ALPHABET[byte % ALPHABET.length];
    }
  }
  return code;
}
