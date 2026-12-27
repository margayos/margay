/* "Open safely" in the file manager's menu, see margay-open-safely. A real add-on instead of a custom action: those live in each user's own settings file. */
#include <thunarx/thunarx.h>

typedef struct { GObject parent; } MargaySafely;
typedef struct { GObjectClass parent; } MargaySafelyClass;
static void menus(ThunarxMenuProviderIface *i);
THUNARX_DEFINE_TYPE_WITH_CODE(MargaySafely, margay_safely, G_TYPE_OBJECT, THUNARX_IMPLEMENT_INTERFACE(THUNARX_TYPE_MENU_PROVIDER, menus))
static void margay_safely_init(MargaySafely *s) { (void)s; }
static void margay_safely_class_init(MargaySafelyClass *c) { (void)c; }

static void open_them(ThunarxMenuItem *item, gpointer files) {
    (void)item; g_spawn_async(NULL, files, NULL, G_SPAWN_DEFAULT, NULL, NULL, NULL, NULL);
}
static void forget(gpointer files, GClosure *c) { (void)c; g_strfreev(files); }

static GList *items(ThunarxMenuProvider *p, GtkWidget *window, GList *files) {
    GStrvBuilder *b = g_strv_builder_new(); int n = 0; (void)p; (void)window;
    g_strv_builder_add(b, "/usr/local/bin/margay-open-safely");
    for (GList *f = files; f && n >= 0; f = f->next) { /* up to five files that are really here */
        g_autoptr(GFile) at = thunarx_file_info_get_location(f->data); g_autofree char *path = at ? g_file_get_path(at) : NULL;
        if (!path || thunarx_file_info_is_directory(f->data) || n == 5) n = -1; else { g_strv_builder_add(b, path); n++; }
    }
    GStrv command = g_strv_builder_end(b); g_strv_builder_unref(b);
    if (n < 1) { g_strfreev(command); return NULL; }
    ThunarxMenuItem *i = thunarx_menu_item_new("margay-open-safely", "Open safely", "In a box without internet, where it can't see your files", "security-high-symbolic");
    g_signal_connect_data(i, "activate", G_CALLBACK(open_them), command, forget, 0); return g_list_append(NULL, i);
}
static void menus(ThunarxMenuProviderIface *i) { i->get_file_menu_items = items; }

G_MODULE_EXPORT void thunar_extension_initialize(ThunarxProviderPlugin *p) { margay_safely_register_type(p); }
G_MODULE_EXPORT void thunar_extension_shutdown(void) {}
G_MODULE_EXPORT void thunar_extension_list_types(const GType **types, gint *n) { static GType t[1]; t[0] = margay_safely_get_type(); *types = t; *n = 1; }
