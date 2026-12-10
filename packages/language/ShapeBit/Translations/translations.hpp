// The shell's translations: the catalog of every package for the person's
// language, over the packages' English catalogs, which hold only plural forms,
// so that a missing translation still reads as English does ("1 file",
// "2 files"). Quickshell's engine loads no catalogs itself (README.md). A
// language written right to left, such as Arabic, mirrors every window of the
// shell as it shows: its rows, its anchors, and its text run from the right.
#pragma once

#include <QObject>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QStringList>
#include <QTranslator>

#include <memory>
#include <vector>

class Translations : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // The language shown, a folder's name such as "pl" or "pt_BR"; at first
    // the session's (LANGUAGE, then LC_ALL, LC_MESSAGES, and LANG), found again
    // when the folder changes, until it is set. Setting it shows the shell in
    // it at once.
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    // Where the catalogs are: one folder a language, one .qm a package.
    Q_PROPERTY(QString folder READ folder WRITE setFolder NOTIFY folderChanged)
    // The languages there are catalogs of, and English, which needs none.
    Q_PROPERTY(QStringList languages READ languages NOTIFY languagesChanged)
    // Whether the language is written right to left, so the windows mirror.
    Q_PROPERTY(bool rightToLeft READ rightToLeft NOTIFY languageChanged)

public:
    Translations(QQmlEngine *engine, QObject *parent = nullptr);
    ~Translations() override;
    static Translations *create(QQmlEngine *engine, QJSEngine *);

    QString language() const { return m_language; }
    void setLanguage(const QString &language);
    QString folder() const { return m_folder; }
    void setFolder(const QString &folder);
    QStringList languages() const;
    bool rightToLeft() const;

    // The session's language, as the folders name them: "bg_BG.UTF-8" is
    // "bg_BG", then "bg"; the first of those with catalogs, or else "en".
    static QString fromEnvironment(const QStringList &folders);
    static QStringList candidates(const QString &locale);

signals:
    void languageChanged();
    void folderChanged();
    void languagesChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void load();
    void release();
    void mirror(QObject *window);

    // The newest, which alone translates and mirrors: a reload of the shell
    // makes a new engine, and a new instance with it, while the old one
    // still lives.
    static inline Translations *s_current = nullptr;

    QQmlEngine *m_engine;
    QString m_language;
    QString m_folder;
    bool m_chosen = false;
    std::vector<std::unique_ptr<QTranslator>> m_translators;
    // Sets LayoutMirroring on a window's content item, which only QML can.
    std::unique_ptr<QObject> m_mirror;
};
