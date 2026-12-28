#include "FormViewStep.h"

#include "GlobalStorage.h"
#include "JobQueue.h"
#include "utils/Gui.h"
#include "utils/Variant.h"

#include <QApplication>
#include <QFrame>
#include <QHBoxLayout>
#include <QKeyEvent>
#include <QLabel>
#include <QMouseEvent>
#include <QPainter>
#include <QScrollArea>
#include <QVBoxLayout>
#include <QWheelEvent>

CALAMARES_PLUGIN_FACTORY_DEFINITION( FormViewStepFactory, registerPlugin< FormViewStep >(); )

namespace
{
// The colours of stylesheet.qss
const QColor Card( "#1E1713" ), Line( "#33281f" ), Text( "#F3E6CF" ), Dim( "#B8A78D" ), Accent( "#E5A63F" ), Dark( "#0E0D0C" );

/// A switch like the ones in MargayOS's Settings
class Toggle : public QAbstractButton
{
public:
    explicit Toggle( QWidget* parent )
        : QAbstractButton( parent )
    {
        setCheckable( true );
        setCursor( Qt::PointingHandCursor );
        setFocusPolicy( Qt::StrongFocus );
        setSizePolicy( QSizePolicy::Fixed, QSizePolicy::Fixed );
    }
    QSize sizeHint() const override { return QSize( 50, 30 ); }

protected:
    void paintEvent( QPaintEvent* ) override
    {
        QPainter p( this );
        p.setRenderHint( QPainter::Antialiasing );
        p.fillRect( rect(), Card );
        const QRectF track = QRectF( rect() ).adjusted( 3, 3, -3, -3 );
        const qreal r = track.height() / 2;
        if ( hasFocus() )
        {
            p.setPen( QPen( Text, 1.5 ) );
            p.setBrush( Qt::NoBrush );
            p.drawRoundedRect( track.adjusted( -2, -2, 2, 2 ), r + 2, r + 2 );
        }
        p.setPen( Qt::NoPen );
        p.setBrush( isChecked() ? Accent : Line );
        p.drawRoundedRect( track, r, r );
        p.setBrush( isChecked() ? Dark : Dim );
        p.drawEllipse( QPointF( isChecked() ? track.right() - r : track.left() + r, track.center().y() ), r - 4, r - 4 );
    }
};

/// A list of choices that the mouse wheel does not change by accident while scrolling the page
class Choice : public QComboBox
{
public:
    using QComboBox::QComboBox;

protected:
    void wheelEvent( QWheelEvent* e ) override { e->ignore(); }
};

/// With the GTK look, Qt lets Enter open a list. The Enter that closes an open list then opened it again at once.
/// The space bar and the arrow keys still open a list.
class NoEnterOnLists : public QObject
{
protected:
    bool eventFilter( QObject* o, QEvent* e ) override
    {
        const auto* box = e->type() == QEvent::KeyPress ? qobject_cast< QComboBox* >( o ) : nullptr;
        const int key = box && !box->isEditable() ? static_cast< QKeyEvent* >( e )->key() : 0;
        return key == Qt::Key_Return || key == Qt::Key_Enter;
    }
};

/// The whole Line works, not just the switch at its end
class Row : public QFrame
{
public:
    Row( QWidget* parent, bool first )
        : QFrame( parent )
    {
        setObjectName( QStringLiteral( "formRow" ) );
        setStyleSheet( QStringLiteral( "#formRow { background: transparent; border: none; %1 }" )
                           .arg( first ? QString() : QStringLiteral( "border-top: 1px solid %1;" ).arg( Line.name() ) ) );
    }
    QAbstractButton* toggle = nullptr;

protected:
    void mouseReleaseEvent( QMouseEvent* e ) override
    {
        if ( toggle )
        {
            toggle->toggle();
            toggle->setFocus();
        }
        QFrame::mouseReleaseEvent( e );
    }
};

QLabel*
label( QWidget* parent, const QString& words, const QColor& colour, int size, bool bold = false )
{
    auto* l = new QLabel( words, parent );
    l->setWordWrap( true );
    l->setTextFormat( Qt::PlainText );
    l->setStyleSheet( QStringLiteral( "background: transparent; border: none; color: %1; font-size: %2pt; font-weight: %3;" )
                          .arg( colour.name() )
                          .arg( size )
                          .arg( bold ? 600 : 400 ) );
    return l;
}

QVariantMap
option( const QVariantMap& field, int index )
{
    return field.value( QStringLiteral( "options" ) ).toList().value( index ).toMap();
}
}  // namespace

FormViewStep::FormViewStep( QObject* parent )
    : Calamares::ViewStep( parent )
{
    // once, for the lists on all pages of the installer
    static QObject* const filter = new NoEnterOnLists;
    qApp->removeEventFilter( filter );
    qApp->installEventFilter( filter );
}

FormViewStep::~FormViewStep()
{
    if ( m_widget && m_widget->parent() == nullptr )
    {
        m_widget->deleteLater();
    }
}

QString
FormViewStep::prettyName() const
{
    return m_label;
}

QWidget*
FormViewStep::widget()
{
    if ( !m_widget )
    {
        m_widget = buildPage();
    }
    return m_widget;
}

void
FormViewStep::setConfigurationMap( const QVariantMap& configurationMap )
{
    m_label = Calamares::getString( configurationMap, "label" );
    m_title = Calamares::getString( configurationMap, "title" );
    m_config = configurationMap.value( "fields" ).toList();
    widget();
    store();
}

QWidget*
FormViewStep::buildPage()
{
    auto* scroll = new QScrollArea;
    scroll->setWidgetResizable( true );
    scroll->setFrameShape( QFrame::NoFrame );
    scroll->setHorizontalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    scroll->setFocusPolicy( Qt::NoFocus );
    auto* page = new QWidget;
    auto* column = new QVBoxLayout( page );
    column->setContentsMargins( 12, 6, 18, 6 );
    column->setSpacing( 6 );
    scroll->setWidget( page );

    const int size = Calamares::defaultFontSize();
    if ( !m_title.isEmpty() )
    {
        column->addWidget( label( page, m_title, Text, size ) );
    }

    QVBoxLayout* rows = nullptr;
    for ( const auto& entry : m_config )
    {
        const auto field = entry.toMap();
        const QString heading = field.value( "heading" ).toString();
        if ( !heading.isEmpty() || !rows )
        {
            if ( !heading.isEmpty() )
            {
                column->addSpacing( 4 );
                column->addWidget( label( page, heading, Accent, size, true ) );
            }
            auto* box = new QFrame( page );
            box->setObjectName( QStringLiteral( "formBox" ) );
            box->setStyleSheet( QStringLiteral( "#formBox { background: %1; border: 1px solid %2; border-radius: 10px; }" )
                                    .arg( Card.name(), Line.name() ) );
            rows = new QVBoxLayout( box );
            rows->setContentsMargins( 1, 1, 1, 1 );
            rows->setSpacing( 0 );
            column->addWidget( box );
            if ( !heading.isEmpty() )
            {
                continue;
            }
        }

        const QString name = field.value( "name" ).toString();
        const QString description = field.value( "description" ).toString();
        auto* row = new Row( page, rows->count() == 0 );
        auto* across = new QHBoxLayout( row );
        across->setContentsMargins( 14, 7, 12, 7 );
        across->setSpacing( 16 );
        auto* words = new QVBoxLayout;
        words->setSpacing( 1 );
        words->addWidget( label( row, name, Text, size ) );
        if ( !description.isEmpty() )
        {
            words->addWidget( label( row, description, Dim, size - 1 ) );
        }
        across->addLayout( words, 1 );

        Field f;
        f.config = field;
        const auto options = field.value( "options" ).toList();
        if ( options.isEmpty() )
        {
            f.toggle = row->toggle = new Toggle( row );
            f.toggle->setChecked( field.value( "default" ).toBool() );
            f.toggle->setAccessibleName( name );
            f.toggle->setAccessibleDescription( description );
            across->addWidget( f.toggle, 0, Qt::AlignVCenter );
            row->setCursor( Qt::PointingHandCursor );
        }
        else
        {
            f.choice = new Choice( row );
            for ( const auto& o : options )
            {
                f.choice->addItem( o.toMap().value( "name" ).toString(), o.toMap().value( "id" ).toString() );
            }
            f.choice->setCurrentIndex( qMax( 0, f.choice->findData( field.value( "default" ).toString() ) ) );
            f.choice->setAccessibleName( name );
            f.choice->setAccessibleDescription( description );
            f.choice->setMinimumWidth( 230 );
            f.choice->setStyleSheet( QStringLiteral( "QComboBox { background: %1; border: 1px solid %2; border-radius: 6px; padding: 5px 9px; }" ).arg( Dark.name(), Line.name() ) );
            across->addWidget( f.choice, 0, Qt::AlignVCenter );
        }
        m_fields.append( f );
        rows->addWidget( row );
    }
    column->addStretch( 1 );
    return scroll;
}

void
FormViewStep::store() const
{
    QVariantMap answers;
    for ( const auto& f : m_fields )
    {
        answers.insert( f.config.value( "id" ).toString(),
                        f.toggle ? QVariant( f.toggle->isChecked() ) : f.choice ? f.choice->currentData() : QVariant() );
    }
    Calamares::JobQueue::instance()->globalStorage()->insert( QStringLiteral( "margayform_" ) + moduleInstanceKey().id(), answers );
}

void
FormViewStep::onLeave()
{
    store();
}

QString
FormViewStep::prettyStatus() const
{
    QStringList parts;
    for ( const auto& f : m_fields )
    {
        const QString part = f.toggle ? f.config.value( f.toggle->isChecked() ? "when-on" : "when-off" ).toString()
            : f.choice                ? option( f.config, f.choice->currentIndex() ).value( "summary" ).toString()
                                      : QString();
        if ( !part.isEmpty() )
        {
            parts.append( part );
        }
    }
    QString all = parts.join( QStringLiteral( ", " ) );
    return all.isEmpty() ? all : all.left( 1 ).toUpper() + all.mid( 1 ) + QStringLiteral( "." );
}
