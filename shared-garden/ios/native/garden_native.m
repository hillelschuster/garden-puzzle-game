// The iPhone parts Godot lacks, as a tiny GDExtension written against its plain C interface.
// It adds one class with static methods:
//   ClassDB.class_call_static("GardenNative", "share", message, file_path) -> bool
//   ClassDB.class_call_static("GardenNative", "open_url", https_address) -> bool
//   ClassDB.class_call_static("GardenNative", "close_page") -> bool
// open_url shows a web page in Apple's own in-app Safari sheet, which App Review asks for where
// an app sends someone to sign in (instead of throwing them out to the browser).
// On a Mac (the computer that exports the app) it loads and does nothing.
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#if TARGET_OS_IOS
#import <SafariServices/SafariServices.h>
#import <UIKit/UIKit.h>
#endif
#include <string.h>

#include "gdextension_interface.h"

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceGetProcAddress get_proc;
static GDExtensionInterfaceStringNameNewWithLatin1Chars string_name_new;
static GDExtensionInterfaceStringNewWithUtf8Chars string_new;
static GDExtensionInterfaceStringToUtf8Chars string_to_utf8;
static GDExtensionTypeFromVariantConstructorFunc string_from_variant;
static GDExtensionVariantFromTypeConstructorFunc variant_from_bool;
static GDExtensionPtrDestructor destroy_string;

#define LOAD(var, type, name) var = (type)get_proc(name)

// A Godot String or StringName is one pointer wide.
typedef struct { void *opaque; } Word;

static NSString *to_ns(const void *string) {
	GDExtensionInt length = string_to_utf8(string, NULL, 0);
	if (length <= 0) return @"";
	NSMutableData *bytes = [NSMutableData dataWithLength:(NSUInteger)length];
	string_to_utf8(string, (char *)bytes.mutableBytes, length);
	return [[NSString alloc] initWithData:bytes encoding:NSUTF8StringEncoding] ?: @"";
}

#if TARGET_OS_IOS
static UIViewController *top_controller(void) {
	UIWindow *window = nil;
	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
		if (![scene isKindOfClass:UIWindowScene.class]) continue;
		for (UIWindow *one in ((UIWindowScene *)scene).windows) {
			if (window == nil || one.isKeyWindow) window = one;
		}
	}
	UIViewController *top = window.rootViewController;
	while (top.presentedViewController != nil) top = top.presentedViewController;
	return top;
}
#endif

// The phone's share sheet with a message, a file, or both.
static bool share(NSString *message, NSString *path) {
#if TARGET_OS_IOS
	NSMutableArray *items = [NSMutableArray array];
	if (path.length > 0) [items addObject:[NSURL fileURLWithPath:path]];
	if (message.length > 0) [items addObject:message];
	UIViewController *top = top_controller();
	if (items.count == 0 || top == nil || [top isKindOfClass:UIActivityViewController.class]) return false;
	UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
	// An iPad needs a place to point the sheet from.
	sheet.popoverPresentationController.sourceView = top.view;
	sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMaxY(top.view.bounds) - 1, 1, 1);
	[top presentViewController:sheet animated:YES completion:nil];
	return true;
#else
	return false;
#endif
}

// A web page over the game, with a Done button back to it.
static bool open_url(NSString *address) {
#if TARGET_OS_IOS
	NSURL *url = [NSURL URLWithString:address];
	// Safari's sheet takes web addresses only; anything else would crash it.
	if (url == nil || !([url.scheme isEqualToString:@"https"] || [url.scheme isEqualToString:@"http"])) return false;
	UIViewController *top = top_controller();
	if (top == nil || [top isKindOfClass:SFSafariViewController.class]) return false;
	SFSafariViewController *page = [[SFSafariViewController alloc] initWithURL:url];
	// A card over the game, not a full screen: Godot stops drawing when its view leaves the screen.
	page.modalPresentationStyle = UIModalPresentationPageSheet;
	[top presentViewController:page animated:YES completion:nil];
	return true;
#else
	return false;
#endif
}

// Puts away whatever is over the game (the web page or the share sheet). The screen tour uses it.
static bool close_page(void) {
#if TARGET_OS_IOS
	UIViewController *top = top_controller();
	if (top.presentingViewController == nil) return false;
	[top dismissViewControllerAnimated:YES completion:nil];
	return true;
#else
	return false;
#endif
}

// The methods: each takes Strings and returns a bool.
typedef struct {
	const char *name;
	int count;
	const char *arguments[2];
	bool (*run)(NSString *first, NSString *second);
} Method;

static bool run_share(NSString *message, NSString *path) { return share(message, path); }
static bool run_open_url(NSString *address, NSString *unused) { return open_url(address); }

static bool run_close_page(NSString *unused, NSString *also_unused) { return close_page(); }

static const Method methods[] = {
	{"share", 2, {"message", "path"}, run_share},
	{"open_url", 1, {"url", NULL}, run_open_url},
	{"close_page", 0, {NULL, NULL}, run_close_page},
};

// Called with Variants...
static void call_method(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args,
		GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	const Method *method = userdata;
	if (count != method->count) {
		error->error = count < method->count ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = method->count;
		return;
	}
	NSString *values[2] = {@"", @""};
	for (int i = 0; i < method->count; i++) {
		Word string = {0};
		string_from_variant(&string, (GDExtensionVariantPtr)args[i]);
		values[i] = to_ns(&string);
		destroy_string(&string);
	}
	GDExtensionBool done = method->run(values[0], values[1]);
	variant_from_bool(result, &done);
	error->error = GDEXTENSION_CALL_OK;
}

// ...or with the values themselves.
static void ptrcall_method(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	const Method *method = userdata;
	*(GDExtensionBool *)result = method->run(to_ns(args[0]), method->count > 1 ? to_ns(args[1]) : @"");
}

static Word class_name, empty_name, empty_hint;

static void add_method(const Method *entry) {
	Word method_name, argument_names[2];
	string_name_new(&method_name, entry->name, 1);
	GDExtensionPropertyInfo returned = {GDEXTENSION_VARIANT_TYPE_BOOL, &empty_name, &empty_name, 0, &empty_hint, 6};
	GDExtensionPropertyInfo arguments[2];
	GDExtensionClassMethodArgumentMetadata metadata[2] = {0};
	for (int i = 0; i < entry->count; i++) {
		string_name_new(&argument_names[i], entry->arguments[i], 1);
		arguments[i] = (GDExtensionPropertyInfo){GDEXTENSION_VARIANT_TYPE_STRING, &argument_names[i], &empty_name, 0, &empty_hint, 6};
	}
	GDExtensionClassMethodInfo info;
	memset(&info, 0, sizeof(info));
	info.name = &method_name;
	info.method_userdata = (void *)entry;
	info.call_func = call_method;
	info.ptrcall_func = ptrcall_method;
	info.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	info.has_return_value = 1;
	info.return_value_info = &returned;
	info.argument_count = entry->count;
	info.arguments_info = arguments;
	info.arguments_metadata = metadata;
	GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
	LOAD(register_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
	register_method(library, &class_name, &info); // Godot copies what it is given
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	Word parent_name;
	string_name_new(&class_name, "GardenNative", 1);
	string_name_new(&parent_name, "RefCounted", 1);
	string_name_new(&empty_name, "", 1);
	string_new(&empty_hint, "");

	GDExtensionClassCreationInfo6 info;
	memset(&info, 0, sizeof(info));
	info.is_abstract = 1; // static methods only
	info.is_exposed = 1;
	GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
	LOAD(register_class, GDExtensionInterfaceClassdbRegisterExtensionClass6, "classdb_register_extension_class6");
	register_class(library, &class_name, &parent_name, &info);
	for (size_t i = 0; i < sizeof(methods) / sizeof(methods[0]); i++) add_method(&methods[i]);
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {}

__attribute__((visibility("default"))) GDExtensionBool garden_native_init(GDExtensionInterfaceGetProcAddress p_get_proc,
		GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	get_proc = p_get_proc;
	library = p_library;
	LOAD(string_name_new, GDExtensionInterfaceStringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars");
	LOAD(string_new, GDExtensionInterfaceStringNewWithUtf8Chars, "string_new_with_utf8_chars");
	LOAD(string_to_utf8, GDExtensionInterfaceStringToUtf8Chars, "string_to_utf8_chars");
	GDExtensionInterfaceGetVariantToTypeConstructor to_type;
	LOAD(to_type, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor");
	string_from_variant = to_type(GDEXTENSION_VARIANT_TYPE_STRING);
	GDExtensionInterfaceGetVariantFromTypeConstructor from_type;
	LOAD(from_type, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor");
	variant_from_bool = from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
	GDExtensionInterfaceVariantGetPtrDestructor destructor;
	LOAD(destructor, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
	destroy_string = destructor(GDEXTENSION_VARIANT_TYPE_STRING);
	r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r_initialization->initialize = initialize;
	r_initialization->deinitialize = deinitialize;
	return 1;
}
