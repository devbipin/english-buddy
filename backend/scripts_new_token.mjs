// Prints a new random device token. Put it in DEVICE_TOKENS on the server and in the app's Parent settings.
import { randomBytes } from "node:crypto";
console.log(randomBytes(24).toString("base64url"));
