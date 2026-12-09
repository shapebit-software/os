#include "qrcode.h"

#include <QPainter>
#include <qrencode.h>

namespace {
// The light margin a reader needs around the code, in modules.
constexpr int quietZone = 2;
}

QrCode::QrCode(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    connect(this, &QrCode::colorChanged, this, [this] { update(); });
}

QrCode::~QrCode()
{
    forget();
}

void QrCode::forget()
{
    m_text.fill(QChar(0));
    m_text.clear();
    m_dark.fill(false);
    m_dark.clear();
    m_modules = 0;
}

void QrCode::setText(const QString &text)
{
    if (text == m_text)
        return;
    forget();
    m_text = text;
    if (!text.isEmpty()) {
        QByteArray bytes = text.toUtf8();
        if (QRcode *code = QRcode_encodeString8bit(bytes.constData(), 0, QR_ECLEVEL_M)) {
            m_modules = code->width;
            m_dark.resize(m_modules * m_modules);
            for (int i = 0; i < m_dark.size(); ++i)
                m_dark.setBit(i, code->data[i] & 1);
            // libqrencode's copy of the key goes with it.
            std::fill_n(code->data, m_dark.size(), 0);
            QRcode_free(code);
        }
        bytes.fill(0);
    }
    emit textChanged();
    update();
}

void QrCode::paint(QPainter *painter)
{
    if (m_modules == 0)
        return;
    const qreal side = qMin(width(), height());
    const qreal module = side / (m_modules + 2 * quietZone);
    painter->fillRect(QRectF(0, 0, side, side), m_background);
    painter->setPen(Qt::NoPen);
    painter->setBrush(m_color);
    for (int y = 0; y < m_modules; ++y)
        for (int x = 0; x < m_modules; ++x)
            if (m_dark.testBit(y * m_modules + x))
                painter->drawRect(QRectF((x + quietZone) * module, (y + quietZone) * module, module, module));
}
