// What the D-Bus object needs from the machine. SystemEngine works on real
// disks; SimulatedEngine fakes them for UI development and tests.
#pragma once

#include "command.h"
#include "disks.h"

#include <QObject>

// Checks that the machine can keep the disk's key in its TPM: UEFI, Secure
// Boot on with the firmware's keys (not in Setup Mode), and a TPM 2.0.
// Without Secure Boot, anything could start and ask the TPM for the key.
// Throws Failure.
inline void checkMachine(const QVariantMap &capabilities)
{
    const auto has = [&capabilities](const char *name) { return capabilities.value(QLatin1String(name)).toBool(); };
    if (!has("uefi"))
        throw Failure{QStringLiteral("no-uefi"), QStringLiteral("This machine did not start in UEFI mode")};
    // Setup Mode has no keys, so Secure Boot is off in it too.
    if (has("setupMode"))
        throw Failure{QStringLiteral("setup-mode"), QStringLiteral("Secure Boot has no keys: the firmware is in Setup Mode")};
    if (!has("secureBoot"))
        throw Failure{QStringLiteral("no-secure-boot"), QStringLiteral("Secure Boot is off")};
    if (!has("tpm2"))
        throw Failure{QStringLiteral("no-tpm2"), QStringLiteral("This machine has no usable TPM 2.0")};
}

struct Plan {
    QString disk; // Disk::id
    qint64 diskSize = 0; // As reviewed; a different size is a different disk.
    QString userName;
    QString realName;
    quint64 homeSize = 0; // 0: defaultHomeSize().
    // Settings of the installed system; empty leaves the image's default.
    QString locale;
    QString keyboardLayout; // XKB layout, with its variant in parentheses.
    QString timeZone;
};

class Engine : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    virtual QVariantMap capabilities() = 0;
    virtual QList<Disk> disks() = 0;
    // Wi-Fi networks in range: ssid, strength, security, connected.
    virtual QList<QVariantMap> networks() = 0;
    // Returns once connected. Throws Failure.
    virtual void connectNetwork(const QString &ssid, const QByteArray &password) = 0;
    // Starts the installation and returns; progress arrives as signals.
    virtual void install(const Plan &plan, const QByteArray &password) = 0;
    // Stops an installation that has not yet touched the disk.
    virtual void cancel() = 0;
    virtual void reboot() = 0;

signals:
    void phaseChanged(const QString &phase);
    void failed(const QString &code, const QString &message);
    void finished(const QByteArray &recoveryKey);
};
