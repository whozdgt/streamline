#pragma once

// The GitHub repository that publishes releases, as "owner/repo".
// While this is empty, the app never contacts GitHub and the Updates page says updates aren't set up.
inline constexpr const char *kUpdateRepo = "whozdgt/Streamline";

// The public half of the key that signs every published update (Ed25519). CI signs latest.json with the private half,
// kept only in the repository secret UPDATE_SIGNING_KEY; the app installs a download only when latest.json carries a
// valid signature from this key and the file's SHA-256 matches the one it names. So someone who gets into the GitHub
// account or a release can't hand everyone a changed installer: they would also need the private key.
// To replace the key: put the new public key here, ship that build signed with the OLD key, then switch the secret.
inline constexpr unsigned char kUpdatePublicKey[32] = {
    0xfd, 0xd4, 0x15, 0x59, 0x53, 0xbf, 0x0e, 0x64, 0xe6, 0xc6, 0x73, 0xe1, 0x19, 0x49, 0xdd, 0x95,
    0x92, 0x6b, 0xba, 0x38, 0x87, 0xfc, 0x22, 0x31, 0xdc, 0x0a, 0xee, 0x3b, 0x06, 0x8b, 0xb3, 0x87,
};
