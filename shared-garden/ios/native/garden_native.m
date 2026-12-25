// The iPhone parts Godot lacks, as a tiny GDExtension written against its plain C interface.
// It adds one class with static methods:
//   ClassDB.class_call_static("GardenNative", "share", message, file_path) -> bool
// On a Mac (the computer that exports the app) it loads and does nothing.
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#if TARGET_OS_IOS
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

// share(message: String, path: String) -> bool, called with Variants...
static void call_share(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args,
		GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	if (count != 2) {
		error->error = count < 2 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = 2;
		return;
	}
	Word message = {0}, path = {0};
	string_from_variant(&message, (GDExtensionVariantPtr)args[0]);
	string_from_variant(&path, (GDExtensionVariantPtr)args[1]);
	GDExtensionBool sent = share(to_ns(&message), to_ns(&path));
	destroy_string(&message);
	destroy_string(&path);
	variant_from_bool(result, &sent);
	error->error = GDEXTENSION_CALL_OK;
}

// ...or with the values themselves.
static void ptrcall_share(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	*(GDExtensionBool *)result = share(to_ns(args[0]), to_ns(args[1]));
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	static Word class_name, parent_name, method_name, empty_name, message_name, path_name, empty_hint;
	string_name_new(&class_name, "GardenNative", 1);
	string_name_new(&parent_name, "RefCounted", 1);
	string_name_new(&method_name, "share", 1);
	string_name_new(&empty_name, "", 1);
	string_name_new(&message_name, "message", 1);
	string_name_new(&path_name, "path", 1);
	string_new(&empty_hint, "");

	GDExtensionClassCreationInfo6 info;
	memset(&info, 0, sizeof(info));
	info.is_abstract = 1; // static methods only
	info.is_exposed = 1;
	GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
	LOAD(register_class, GDExtensionInterfaceClassdbRegisterExtensionClass6, "classdb_register_extension_class6");
	register_class(library, &class_name, &parent_name, &info);

	static GDExtensionPropertyInfo returned, arguments[2];
	static GDExtensionClassMethodArgumentMetadata metadata[2];
	returned = (GDExtensionPropertyInfo){GDEXTENSION_VARIANT_TYPE_BOOL, &empty_name, &empty_name, 0, &empty_hint, 6};
	arguments[0] = (GDExtensionPropertyInfo){GDEXTENSION_VARIANT_TYPE_STRING, &message_name, &empty_name, 0, &empty_hint, 6};
	arguments[1] = (GDExtensionPropertyInfo){GDEXTENSION_VARIANT_TYPE_STRING, &path_name, &empty_name, 0, &empty_hint, 6};
	GDExtensionClassMethodInfo method;
	memset(&method, 0, sizeof(method));
	method.name = &method_name;
	method.call_func = call_share;
	method.ptrcall_func = ptrcall_share;
	method.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	method.has_return_value = 1;
	method.return_value_info = &returned;
	method.argument_count = 2;
	method.arguments_info = arguments;
	method.arguments_metadata = metadata;
	GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
	LOAD(register_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
	register_method(library, &class_name, &method);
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
