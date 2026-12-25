// Gardener names: what other players see and search for, so they are checked before they exist.
// Latin or Hebrew letters and digits, with single spaces, - or _ between them.

export const MIN = 3, MAX = 16;
const SHAPE = /^[A-Za-z0-9\u05D0-\u05EA]+([ _-][A-Za-z0-9\u05D0-\u05EA]+)*$/;

// Words that may not be in a name. Written rotated by 13 letters so the file stays readable.
const rot13 = (s) => s.replace(/[a-z]/g, (c) => String.fromCharCode(((c.charCodeAt(0) - 97 + 13) % 26) + 97));
// Refused anywhere in a name.
const INSIDE = [
  "shpx", "fuvg", "phag", "ovgpu", "avttre", "avttn", "snttbg", "ergneq", "juber", "fyhg", "cbea", "cravf",
  "intvan", "nffubyr", "onfgneq", "qvpxurnq", "jnaxre", "uvgyre", "uvgyre", "anmv", "crqbcuvy", "xvxr",
  "puvax", "fcvpx", "genaal", "xvyylbhefrys", "oybjwbo", "ohgguby", "pbpxfhpx", "qvyqb", "betnfz",
].map(rot13);
// Refused only as a whole word, because they sit inside harmless names too.
const WHOLE = ["encvfg", "xlf", "nff", "frk", "phz", "pbpx", "qvpx", "gvg", "gvgf", "encr", "xxx", "ubr", "snt", "cbb", "crr"].map(rot13);
const HEBREW = ["זונה", "שרמוטה", "כוסאמק", "בןזונה", "מניאק", "זיין", "נאצי", "היטלר"];
const RESERVED = ["admin", "administrator", "moderator", "mod", "support", "system", "official", "staff", "owner",
  "claude", "anthropic", "google", "apple", "sharedgarden", "gardener", "friend", "you", "null", "undefined"];

/** Two names with the same key count as the same name. */
export const keyOf = (name) => name.normalize("NFC").toLowerCase().replace(/[ _-]+/g, "");

const unleet = (s) => s.replace(/0/g, "o").replace(/1/g, "i").replace(/3/g, "e").replace(/4/g, "a")
  .replace(/5/g, "s").replace(/7/g, "t");

/** The name as it will be kept, or null with why: "bad_name" or "rude_name". */
export function check(raw) {
  if (typeof raw !== "string") return { error: "bad_name" };
  const name = raw.normalize("NFC").trim().replace(/ +/g, " ");
  if (name.length < MIN || name.length > MAX || !SHAPE.test(name)) return { error: "bad_name" };
  if (/[A-Za-z]/.test(name) && /[\u05D0-\u05EA]/.test(name)) return { error: "bad_name" }; // look-alikes
  const key = keyOf(name);
  if (RESERVED.includes(key)) return { error: "rude_name" };
  const plain = unleet(key);
  const words = unleet(name.toLowerCase()).split(/[ _-]+/);
  const squeezed = plain.replace(/(.)\1{2,}/g, "$1");
  if (INSIDE.some((w) => plain.includes(w) || squeezed.includes(w)) || HEBREW.some((w) => key.includes(w)) ||
      WHOLE.some((w) => words.includes(w) || plain === w)) {
    return { error: "rude_name" };
  }
  return { name, key };
}
