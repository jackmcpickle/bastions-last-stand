// Game Center sign-in for the iPhone build, as a Godot extension class with two static
// methods. `scripts/build-game ios` compiles it; game/game_center.gd is its only caller.
//
//   BastionGameCenter.sign_in()          starts, and may show Apple's own login
//   BastionGameCenter.answer() -> String JSON once the phone has answered, "" until then
//
// The answer is {"error": "signed_out" | "failed"} or the signed identity that
// server/src/login/native.ts checks. Everything here runs on the main thread, as Godot does.

#import <GameKit/GameKit.h>

#include "gdextension_interface.h"

static NSString *answer = @"";
static BOOL waiting = NO;

static void finish(NSDictionary *result) {
	waiting = NO;
	NSData *json = [NSJSONSerialization dataWithJSONObject:result options:0 error:nil];
	answer = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
}

static void fail(NSError *error) {
	NSLog(@"Game Center: %@", error);
	BOOL signed_out = [error.domain isEqualToString:GKErrorDomain] &&
			(error.code == GKErrorCancelled || error.code == GKErrorNotAuthenticated);
	finish(@{@"error" : signed_out ? @"signed_out" : @"failed"});
}

static void sign_identity(void) {
	GKLocalPlayer *player = GKLocalPlayer.localPlayer;
	[player fetchItemsForIdentityVerificationSignature:^(NSURL *key, NSData *signature,
			NSData *salt, uint64_t timestamp, NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{
			if (!waiting) {
				return;
			}
			if (error || !key || !signature || !salt) {
				fail(error);
				return;
			}
			finish(@{
				@"team_player_id" : player.teamPlayerID,
				@"public_key_url" : key.absoluteString,
				@"signature" : [signature base64EncodedStringWithOptions:0],
				@"salt" : [salt base64EncodedStringWithOptions:0],
				@"timestamp" : @(timestamp),
			});
		});
	}];
}

#if TARGET_OS_IPHONE
static void show(UIViewController *page) {
	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
		if (![scene isKindOfClass:UIWindowScene.class]) {
			continue;
		}
		for (UIWindow *window in ((UIWindowScene *)scene).windows) {
			if (!window.isKeyWindow) {
				continue;
			}
			UIViewController *top = window.rootViewController;
			while (top.presentedViewController) {
				top = top.presentedViewController;
			}
			[top presentViewController:page animated:YES completion:nil];
			return;
		}
	}
	fail(nil);
}
#else
// Only for trying the class out on a Mac. The Mac game has no Game Center.
static void show(NSViewController *page) {
	fail(nil);
}
#endif

static void sign_in(void) {
	answer = @"";
	waiting = YES;
	if (GKLocalPlayer.localPlayer.authenticated) {
		sign_identity();
		return;
	}
	// GameKit also calls this later, when the player comes back to the game for example
	GKLocalPlayer.localPlayer.authenticateHandler = ^(__kindof id page, NSError *error) {
		if (!waiting) {
			return;
		}
		if (page) {
			show(page);
		} else if (GKLocalPlayer.localPlayer.authenticated) {
			sign_identity();
		} else {
			fail(error);
		}
	};
}

// The rest tells Godot about the class.

static GDExtensionInterfaceStringNewWithUtf8Chars new_string;
static GDExtensionInterfaceStringNameNewWithLatin1Chars new_name;
static GDExtensionPtrDestructor free_string;
static GDExtensionPtrDestructor free_name;
static GDExtensionVariantFromTypeConstructorFunc variant_from_string;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionClassLibraryPtr library;

// Godot's String and StringName are both one pointer
typedef struct {
	void *data;
} GodotText;

static void sign_in_call(void *data, GDExtensionClassInstancePtr object,
		const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result,
		GDExtensionCallError *error) {
	sign_in();
}

static void sign_in_ptrcall(void *data, GDExtensionClassInstancePtr object,
		const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	sign_in();
}

static void answer_call(void *data, GDExtensionClassInstancePtr object,
		const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result,
		GDExtensionCallError *error) {
	GodotText text;
	new_string(&text, answer.UTF8String);
	variant_from_string(result, &text);
	free_string(&text);
}

static void answer_ptrcall(void *data, GDExtensionClassInstancePtr object,
		const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	free_string(result);
	new_string(result, answer.UTF8String);
}

static void free_instance(void *data, GDExtensionClassInstancePtr object) {
}

static void add_method(GodotText *class_name, const char *method, GDExtensionClassMethodCall call,
		GDExtensionClassMethodPtrCall ptrcall, BOOL returns_text) {
	GodotText name, nothing, hint;
	new_name(&name, method, false);
	new_name(&nothing, "", false);
	new_string(&hint, "");
	GDExtensionPropertyInfo text = {
		.type = GDEXTENSION_VARIANT_TYPE_STRING,
		.name = &nothing,
		.class_name = &nothing,
		.hint_string = &hint,
		.usage = 6, // PROPERTY_USAGE_DEFAULT
	};
	GDExtensionClassMethodInfo info = {
		.name = &name,
		.call_func = call,
		.ptrcall_func = ptrcall,
		.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC,
		.has_return_value = returns_text,
		.return_value_info = returns_text ? &text : NULL,
	};
	register_method(library, class_name, &info);
	free_string(&hint);
	free_name(&nothing);
	free_name(&name);
}

static void initialize(void *data, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	GodotText name, parent;
	new_name(&name, "BastionGameCenter", false);
	new_name(&parent, "Object", false);
	GDExtensionClassCreationInfo6 info = {
		.is_abstract = true,
		.is_exposed = true,
		.free_instance_func = free_instance,
	};
	register_class(library, &name, &parent, &info);
	add_method(&name, "sign_in", sign_in_call, sign_in_ptrcall, NO);
	add_method(&name, "answer", answer_call, answer_ptrcall, YES);
	free_name(&parent);
	free_name(&name);
}

static void deinitialize(void *data, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	waiting = NO;
	GodotText name;
	new_name(&name, "BastionGameCenter", false);
	unregister_class(library, &name);
	free_name(&name);
}

GDExtensionBool bastion_game_center_init(GDExtensionInterfaceGetProcAddress get,
		GDExtensionClassLibraryPtr for_library, GDExtensionInitialization *setup) {
	library = for_library;
	new_string = (GDExtensionInterfaceStringNewWithUtf8Chars)get("string_new_with_utf8_chars");
	new_name = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get(
			"string_name_new_with_latin1_chars");
	GDExtensionInterfaceVariantGetPtrDestructor destructor =
			(GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor");
	free_string = destructor(GDEXTENSION_VARIANT_TYPE_STRING);
	free_name = destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	variant_from_string = ((GDExtensionInterfaceGetVariantFromTypeConstructor)get(
			"get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get(
			"classdb_register_extension_class6");
	register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get(
			"classdb_register_extension_class_method");
	unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get(
			"classdb_unregister_extension_class");
	setup->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	setup->initialize = initialize;
	setup->deinitialize = deinitialize;
	return true;
}
