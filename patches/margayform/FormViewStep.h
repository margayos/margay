/* A page of choices and switches, read from the module's configuration file (see privacy.conf for how it looks).
 * The answers land in the global storage as "margayform_<instance>": { id: value }.
 */
#ifndef MARGAYFORM_FORMVIEWSTEP_H
#define MARGAYFORM_FORMVIEWSTEP_H

#include "DllMacro.h"
#include "utils/PluginFactory.h"
#include "viewpages/ViewStep.h"

#include <QAbstractButton>
#include <QComboBox>
#include <QPointer>
#include <QVariantList>
#include <QWidget>

class PLUGINDLLEXPORT FormViewStep : public Calamares::ViewStep
{
    Q_OBJECT

public:
    explicit FormViewStep( QObject* parent = nullptr );
    ~FormViewStep() override;

    QString prettyName() const override;
    QString prettyStatus() const override;
    QWidget* widget() override;

    bool isNextEnabled() const override { return true; }
    bool isBackEnabled() const override { return true; }
    bool isAtBeginning() const override { return true; }
    bool isAtEnd() const override { return true; }

    Calamares::JobList jobs() const override { return Calamares::JobList(); }
    void onLeave() override;
    void setConfigurationMap( const QVariantMap& configurationMap ) override;

private:
    struct Field
    {
        QVariantMap config;
        QPointer< QAbstractButton > toggle;  // a switch, or
        QPointer< QComboBox > choice;
    };

    QWidget* buildPage();
    void store() const;

    QString m_label;
    QString m_title;
    QVariantList m_config;
    QList< Field > m_fields;
    QPointer< QWidget > m_widget;
};

CALAMARES_PLUGIN_FACTORY_DECLARATION( FormViewStepFactory )

#endif
