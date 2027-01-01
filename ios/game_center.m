// Game Center sign-in for the iPhone build, as a Godot extension class with three static
// methods. `GAME_CENTER=1 scripts/build-game ios` compiles it; game/game_center.gd is its only caller.
//
//   BastionGameCenter.sign_in()          starts, and may show Apple's own login
//   BastionGameCenter.cancel()           forgets the login, so nothing pops up later
//   BastionGameCenter.answer() -> String JSON once the phone has answered, "" until then
//
// The answer is {"error": "signed_out" | "failed"} or the signed identity that
// server/src/login/native.ts checks. Everything here runs on the main thread, as Godot does.

#import <GameKit/GameKit.h>

#include "gdextension_interface.h"

static NSString *answer = @"";
static BOOL waiting = NO;
// Apple's login page, when it came after the player cancelled. GameKit may not give it twice.
static id unused_page = nil;
// GameKit's last answer was no, and why
static BOOL refused = NO;
static NSError *refusal = nil;
// This attempt shows a page or has a login to sign, so it will end by itself
static BOOL moving = NO;
static NSUInteger attempt = 0;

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

// GameKit answers once, and then only when the player comes back to the game. Until then,
// trying again gets the same refusal instead of waiting for nothing.
static void repeat_refusal(void) {
	NSUInteger mine = attempt;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		if (waiting && !moving && attempt == mine) {
			fail(refusal);
		}
	});
}

static void sign_in(void) {
	answer = @"";
	waiting = YES;
	moving = NO;
	attempt++;
	if (GKLocalPlayer.localPlayer.authenticated) {
		moving = YES;
		sign_identity();
		return;
	}
	if (unused_page) {
		id page = unused_page;
		unused_page = nil;
		moving = YES;
		show(page);
		return;
	}
	if (refused) {
		repeat_refusal();
	}
	// GameKit also calls this later, when the player comes back to the game for example
	GKLocalPlayer.localPlayer.authenticateHandler = ^(__kindof id page, NSError *error) {
		BOOL authenticated = GKLocalPlayer.localPlayer.authenticated;
		unused_page = waiting ? nil : page;
		refused = !page && !authenticated;
		refusal = error;
		if (!waiting) {
			return;
		}
		moving = YES;
		if (page) {
			show(page);
		} else if (authenticated) {
			sign_identity();
		} else {
			fail(error);
		}
	};
}

static void cancel(void) {
	answer = @"";
	waiting = NO;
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

static void cancel_call(void *data, GDExtensionClassInstancePtr object,
		const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result,
		GDExtensionCallError *error) {
	cancel();
}

static void cancel_ptrcall(void *data, GDExtensionClassInstancePtr object,
		const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	cancel();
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
	add_method(&name, "cancel", cancel_call, cancel_ptrcall, NO);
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
