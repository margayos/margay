/* When you eject a drive that a program still uses, GTK 3 wants to list these programs and asks X11 for their windows. On Wayland
 * that crashes the whole program, for example the file manager (GTK 3.24.52, gtkmountoperation-x11.c). This add-on shows the list
 * itself, without X11. margay-session loads it into every GTK 3 program (GTK_MODULES); on X11 GTK's own window is used. */
#include <gtk/gtk.h>
#include <string.h>
#define DIALOG "margay-busy"

static void (*gtk_show)(GMountOperation *, const char *, GArray *, const char **);
static void (*gtk_aborted)(GMountOperation *);

/* one line per program: its name, and small behind it how it was started */
static char *programs(GArray *pids)
{
    GString *text = g_string_new(NULL);
    for (guint i = 0; i < pids->len && i < 8; i++) {
        g_autofree char *file = g_strdup_printf("/proc/%d/cmdline", (int) g_array_index(pids, GPid, i)), *line = NULL;
        gsize n = 0;
        if (!g_file_get_contents(file, &line, &n, NULL) || !n) continue;
        g_autofree char *base = g_path_get_basename(line);
        for (gsize j = 0; j + 1 < n; j++) if (!line[j] || line[j] == '\n') line[j] = ' ';
        g_autofree char *name = g_utf8_make_valid(base, -1), *all = g_utf8_make_valid(line, -1), *part = g_utf8_truncate_middle(all, 60);
        g_autofree char *markup = g_markup_printf_escaped("%s<b>%s</b>\n<small>%s</small>", text->len ? "\n" : "", name + (*name == '-'), part);
        g_string_append(text, markup);
    }
    if (pids->len > 8) g_string_append(text, "\n…");
    return g_string_free(text, FALSE);
}

static void answered(GtkDialog *dialog, int button, GMountOperation *op)
{
    g_object_set_data(G_OBJECT(op), DIALOG, NULL);
    if (button >= 0) g_mount_operation_set_choice(op, button);
    g_mount_operation_reply(op, button >= 0 ? G_MOUNT_OPERATION_HANDLED : G_MOUNT_OPERATION_ABORTED);
    gtk_widget_destroy(GTK_WIDGET(dialog));
    g_object_unref(op);
}

static void show(GMountOperation *op, const char *message, GArray *pids, const char **choices)
{
    GdkDisplay *display = gdk_display_get_default();
    if (!display || !g_str_has_prefix(G_OBJECT_TYPE_NAME(display), "GdkWayland")) { gtk_show(op, message, pids, choices); return; }
    GtkWidget *dialog = g_object_get_data(G_OBJECT(op), DIALOG);
    if (!dialog) {
        g_auto(GStrv) parts = g_strsplit(message, "\n", 2);
        dialog = gtk_message_dialog_new(gtk_mount_operation_get_parent(GTK_MOUNT_OPERATION(op)), 0, GTK_MESSAGE_WARNING, GTK_BUTTONS_NONE, "%s", parts[0]);
        if (parts[0] && parts[1]) gtk_message_dialog_format_secondary_text(GTK_MESSAGE_DIALOG(dialog), "%s", parts[1]);
        GtkWidget *list = gtk_label_new(NULL);
        gtk_label_set_xalign(GTK_LABEL(list), 0);
        gtk_box_pack_start(GTK_BOX(gtk_message_dialog_get_message_area(GTK_MESSAGE_DIALOG(dialog))), list, FALSE, FALSE, 6);
        g_object_set_data(G_OBJECT(dialog), "list", list);
        for (int i = (int) g_strv_length((char **) choices) - 1; i >= 0; i--) gtk_dialog_add_button(GTK_DIALOG(dialog), choices[i], i);
        g_signal_connect(dialog, "response", G_CALLBACK(answered), g_object_ref(op));
        g_object_set_data(G_OBJECT(op), DIALOG, dialog);
    }
    g_autofree char *text = programs(pids); /* asked again every moment, while programs close */
    gtk_label_set_markup(g_object_get_data(G_OBJECT(dialog), "list"), text);
    gtk_widget_show_all(dialog);
}

static void aborted(GMountOperation *op) /* the drive is free now, or it is gone */
{
    GtkWidget *dialog = g_object_steal_data(G_OBJECT(op), DIALOG);
    if (dialog) { gtk_widget_destroy(dialog); g_object_unref(op); }
    if (gtk_aborted) gtk_aborted(op);
}

G_MODULE_EXPORT void gtk_module_init(int *argc, char ***argv);
void gtk_module_init(int *argc, char ***argv)
{
    (void) argc; (void) argv;
    GMountOperationClass *class = g_type_class_ref(GTK_TYPE_MOUNT_OPERATION); /* kept: the change has to last */
    if (class->show_processes == show) return;
    gtk_show = class->show_processes; gtk_aborted = class->aborted;
    class->show_processes = show; class->aborted = aborted;
}
