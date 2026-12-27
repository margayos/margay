# A page of choices and switches for Calamares. tools/build-aur.sh copies this folder to src/modules/margayform.
calamares_add_plugin(margayform
    TYPE viewmodule
    EXPORT_MACRO PLUGINDLLEXPORT_PRO
    SOURCES
        FormViewStep.cpp
    SHARED_LIB
)
