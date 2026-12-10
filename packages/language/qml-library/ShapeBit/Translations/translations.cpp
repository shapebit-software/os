#include "translations.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QEvent>
#include <QFile>
#include <QGuiApplication>
#include <QHash>
#include <QLocale>
#include <QQuickItem>
#include <QQuickWindow>

using namespace Qt::StringLiterals;

namespace {

const QString English = QStringLiteral("en");

QStringList catalogs(const QString &folder, const QString &language)
{
    QStringList files;
    const QDir dir(folder + u'/' + language);
    for (const QString &name : dir.entryList({QStringLiteral("*.qm")}, QDir::Files, QDir::Name))
        files.append(dir.filePath(name));
    return files;
}

} // namespace

Translations::Translations(QQmlEngine *engine, QObject *parent)
    : QObject(parent), m_engine(engine), m_folder(QStringLiteral("/usr/share/shapebit/translations"))
{
    QQmlComponent mirror(engine);
    mirror.setData("import QtQuick\nQtObject { function apply(item, on) {"
                   " item.LayoutMirroring.enabled = on; item.LayoutMirroring.childrenInherit = on } }",
                   QUrl());
    m_mirror.reset(mirror.create());
    if (!m_mirror)
        qWarning("Translations: %s", qPrintable(mirror.errorString()));
    if (s_current)
        s_current->release();
    s_current = this;
    QCoreApplication::instance()->installEventFilter(this);
    m_language = fromEnvironment(languages());
    load();
    // And again once what is being created now is: a singleton worked out
    // before this one, such as one that the first bar reads, while it is
    // made, keeps the words of then otherwise.
    QMetaObject::invokeMethod(this, [this] { m_engine->retranslate(); }, Qt::QueuedConnection);
}

Translations::~Translations()
{
    release();
    if (s_current == this)
        s_current = nullptr;
}

// No longer the shell's: its catalogs and its mirroring go, so that the
// newest's words and direction are the only ones.
void Translations::release()
{
    QCoreApplication::instance()->removeEventFilter(this);
    for (const auto &translator : m_translators)
        QCoreApplication::removeTranslator(translator.get());
    m_translators.clear();
}

Translations *Translations::create(QQmlEngine *engine, QJSEngine *)
{
    return new Translations(engine);
}

void Translations::setLanguage(const QString &language)
{
    const QString chosen = language.isEmpty() ? English : language;
    m_chosen = true;
    if (chosen == m_language)
        return;
    m_language = chosen;
    load();
    emit languageChanged();
}

void Translations::setFolder(const QString &folder)
{
    if (folder == m_folder)
        return;
    m_folder = folder;
    const QString before = m_language;
    if (!m_chosen)
        m_language = fromEnvironment(languages());
    load();
    emit folderChanged();
    emit languagesChanged();
    if (m_language != before)
        emit languageChanged();
}

QStringList Translations::languages() const
{
    QStringList found{English};
    const QDir dir(m_folder);
    for (const QString &name : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
        if (name != English && !catalogs(m_folder, name).isEmpty())
            found.append(name);
    return found;
}

bool Translations::rightToLeft() const
{
    return QLocale(m_language).textDirection() == Qt::RightToLeft;
}

// Each window as it shows, mirrored for the language.
bool Translations::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::Show && qobject_cast<QQuickWindow *>(watched))
        mirror(watched);
    return QObject::eventFilter(watched, event);
}

void Translations::mirror(QObject *window)
{
    auto *quick = qobject_cast<QQuickWindow *>(window);
    if (!quick || !m_mirror)
        return;
    QMetaObject::invokeMethod(m_mirror.get(), "apply",
                              Q_ARG(QVariant, QVariant::fromValue<QObject *>(quick->contentItem())),
                              Q_ARG(QVariant, rightToLeft()));
}

QStringList Translations::candidates(const QString &locale)
{
    // language[_territory][.codeset][@modifier]
    QString name = locale.section(u'.', 0, 0).section(u'@', 0, 0);
    if (name.isEmpty() || name == u"C" || name == u"POSIX")
        return {};
    QStringList found{name};
    if (name.contains(u'_'))
        found.append(name.section(u'_', 0, 0));
    return found;
}

QString Translations::fromEnvironment(const QStringList &folders)
{
    // The session's, but what Settings > Language & Region wrote since, in
    // environment.d's language.conf, which the session gets at the next
    // sign-in: so the shell, started again, is in it already
    // (packages/language/shell-extension/locales.js), as the Python helpers are
    // (helpers/translations.py).
    QHash<QString, QString> values;
    for (const char *name : {"LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"})
        values.insert(QString::fromLatin1(name), qEnvironmentVariable(name));
    QString config = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (config.isEmpty())
        config = QDir::homePath() + u"/.config"_s;
    // A language.conf with no language in it says the system's, which
    // /etc/locale.conf holds, not the one the session started with.
    const auto read = [](const QString &path) {
        QHash<QString, QString> written;
        QFile file(path);
        if (file.open(QIODevice::ReadOnly | QIODevice::Text))
            for (const QString &line : QString::fromUtf8(file.readAll()).split(u'\n')) {
                const qsizetype equals = line.indexOf(u'=');
                if (!line.startsWith(u'#') && equals >= 0)
                    written.insert(line.left(equals).trimmed(), line.mid(equals + 1).trimmed().remove(u'"'));
            }
        return written;
    };
    const QString chosen = config + u"/environment.d/language.conf"_s;
    if (QFile::exists(chosen)) {
        QHash<QString, QString> written = read(chosen);
        if (written.isEmpty())
            written = read(u"/etc/locale.conf"_s);
        for (const char *name : {"LANGUAGE", "LC_MESSAGES", "LANG"})
            values.insert(QString::fromLatin1(name), written.value(QString::fromLatin1(name)));
    }

    // gettext's order: LANGUAGE, a list, unless the locale is C; then the first
    // of LC_ALL, LC_MESSAGES, and LANG that is set.
    QString locale;
    for (const char *name : {"LC_ALL", "LC_MESSAGES", "LANG"}) {
        locale = values.value(QString::fromLatin1(name));
        if (!locale.isEmpty())
            break;
    }
    QStringList wanted;
    if (!candidates(locale).isEmpty())
        for (const QString &entry : values.value(u"LANGUAGE"_s).split(u':', Qt::SkipEmptyParts))
            wanted.append(candidates(entry));
    wanted.append(candidates(locale));
    for (const QString &name : wanted)
        if (name == English || folders.contains(name))
            return name;
    return English;
}

void Translations::load()
{
    if (s_current != this)
        return;
    for (const auto &translator : m_translators)
        QCoreApplication::removeTranslator(translator.get());
    m_translators.clear();
    // Qt searches the last installed first: the language over English.
    QStringList files = catalogs(m_folder, English);
    if (m_language != English)
        files.append(catalogs(m_folder, m_language));
    for (const QString &file : files) {
        auto translator = std::make_unique<QTranslator>();
        if (translator->load(file) && QCoreApplication::installTranslator(translator.get()))
            m_translators.push_back(std::move(translator));
        else
            qWarning("Translations: could not load %s", qPrintable(file));
    }
    m_engine->setUiLanguage(m_language);
    m_engine->retranslate();
    if (qobject_cast<QGuiApplication *>(QCoreApplication::instance())) {
        QGuiApplication::setLayoutDirection(rightToLeft() ? Qt::RightToLeft : Qt::LeftToRight);
        for (QWindow *window : QGuiApplication::allWindows())
            mirror(window);
    }
}
