// A QR code of `text`, drawn in the item's color on its background, with
// libqrencode: the recovery key's, for a phone to keep. The text never
// leaves the process: it is not written to a file or given to a program.
#pragma once

#include <QBitArray>
#include <QColor>
#include <QQuickPaintedItem>
#include <QtQml/qqmlregistration.h>

class QrCode : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString text READ text WRITE setText NOTIFY textChanged)
    Q_PROPERTY(QColor color MEMBER m_color NOTIFY colorChanged)
    Q_PROPERTY(QColor background MEMBER m_background NOTIFY colorChanged)
    // Modules on a side, without the quiet zone; 0 without a code.
    Q_PROPERTY(int modules READ modules NOTIFY textChanged)
public:
    explicit QrCode(QQuickItem *parent = nullptr);
    ~QrCode() override;

    QString text() const { return m_text; }
    void setText(const QString &text);
    int modules() const { return m_modules; }
    void paint(QPainter *painter) override;

signals:
    void textChanged();
    void colorChanged();

private:
    void forget();

    QString m_text;
    QColor m_color = Qt::black;
    QColor m_background = Qt::white;
    int m_modules = 0;
    QBitArray m_dark;
};
