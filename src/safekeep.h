#pragma once
#include <QString>

// Keeping what's saved on this device to the person it belongs to.
namespace safekeep {

// The app's own folders (settings, data, saved pictures) can only be opened by you. Matters on Linux, where a home
// folder and new files in it can often be read by everyone who uses the computer. Phones, Macs and Windows already
// keep each person's app folders apart.
void lockFolders();

// Windows keeps the settings in the registry, as plain text. seal() scrambles the sign-in key with the person's own
// Windows sign-in first (DPAPI), so a copy of it is no use on another PC or in another Windows account. unseal() gives
// it back, or nothing when it can't; a key saved before this is returned as it is. Elsewhere both change nothing:
// there the folder is what's locked.
QString seal(const QString &secret);
QString unseal(const QString &saved);

} // namespace safekeep
