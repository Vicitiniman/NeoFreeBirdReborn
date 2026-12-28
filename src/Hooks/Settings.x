//
//  Settings.x
//  NeoFreeBird
//

#import "HookHelpers.h"
#import "Settings/ModernSettingsPageViewController.h"

static UIFont* _Nonnull remapFont(UIFont* origFont) {
    UIFont* newFont = getDefaultFont(origFont);
    return newFont != nil ? newFont : origFont;
}

// MARK: - Change font

%hook UIFontPickerViewController
- (void)viewWillAppear:(BOOL)arg1 {
    %orig(arg1);
    if (BHTFontTypeForPicker(self).length == 0) {
        return;
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:[[BHTBundle sharedBundle]
                          localizedStringForKey:@"CUSTOM_FONTS_NAVIGATION_BUTTON_TITLE"]
                style:UIBarButtonItemStylePlain
               target:self
               action:@selector(customFontsHandler)];
}
%new
- (void)customFontsHandler {
    if ([[NSFileManager defaultManager]
            fileExistsAtPath:@"/var/mobile/Library/Fonts/AddedFontCache.plist"]) {
        NSAttributedString* AttString = [[NSAttributedString alloc]
            initWithString:[[BHTBundle sharedBundle] localizedStringForKey:@"CUSTOM_FONTS_MENU_TITLE"]
                attributes:@{
                    NSFontAttributeName: [BHTManager menuTitleFont],
                    NSForegroundColorAttributeName: UIColor.labelColor
                }];
        TFNActiveTextItem* title =
            [[%c(TFNActiveTextItem) alloc] initWithTextModel:[[%c(TFNAttributedTextModel) alloc]
                                                                     initWithAttributedString:AttString]
                                                    activeRanges:nil];

        NSMutableArray* actions = [[NSMutableArray alloc] init];
        [actions addObject:title];

        NSDictionary* plistDictionary = [NSPropertyListSerialization
            propertyListWithData:
                [NSData dataWithContentsOfURL:
                            [NSURL fileURLWithPath:@"/var/mobile/Library/Fonts/AddedFontCache.plist"]]
                         options:NSPropertyListImmutable
                          format:NULL
                           error:nil];
        [plistDictionary enumerateKeysAndObjectsUsingBlock:^(id _Nonnull key, id _Nonnull obj,
                                                             BOOL* _Nonnull stop) {
            @try {
                NSString* fontName = ((NSArray*)[obj valueForKey:@"psNames"]).firstObject;
                TFNActionItem* fontAction = [%c(TFNActionItem)
                    actionItemWithTitle:fontName
                                 action:^{
                                     // AddedFontCache supplies PostScript names,
                                     // so persist a concrete face for both
                                     // regular and bold choices. A family-only
                                     // descriptor often cannot be reopened with
                                     // UIFont fontWithName:.
                                     [self setSelectedFontDescriptor:
                                               [UIFontDescriptor
                                                   fontDescriptorWithFontAttributes:@{
                                                       UIFontDescriptorNameAttribute:
                                                           fontName
                                                   }]];
                                     [self.delegate fontPickerViewControllerDidPickFont:self];
                                 }];
                [actions addObject:fontAction];
            } @catch (NSException* exception) {
                NSLog(@"Unable to find installed fonts /n reason: %@", exception.reason);
            }
        }];

        TFNMenuSheetViewController* alert = [[%c(TFNMenuSheetViewController) alloc]
            initWithActionItems:[NSArray arrayWithArray:actions]];
        [alert tfnPresentedCustomPresentFromViewController:self animated:YES completion:nil];
    } else {
        UIAlertController* errAlert = [UIAlertController
            alertControllerWithTitle:@"BHTwitter"
                             message:[[BHTBundle sharedBundle]
                                         localizedStringForKey:@"CUSTOM_FONTS_TUT_ALERT_MESSAGE"]
                      preferredStyle:UIAlertControllerStyleAlert];

        [errAlert
            addAction:
                [UIAlertAction
                    actionWithTitle:[[BHTBundle sharedBundle]
                                        localizedStringForKey:@"INSTALL_IFONT_BUTTON_TITLE"]
                              style:UIAlertActionStyleDefault
                            handler:^(UIAlertAction* _Nonnull action) {
                                [[UIApplication sharedApplication]
                                              openURL:[NSURL
                                                          URLWithString:
                                                              @"https://apps.apple.com/sa/app/"
                                                              @"ifont-find-install-any-font/id1173222289"]
                                              options:@{}
                                    completionHandler:nil];
                            }]];
        [errAlert addAction:[UIAlertAction
                                actionWithTitle:[[BHTBundle sharedBundle]
                                                    localizedTwitterStringForKey:@"OK_ACTION_LABEL"]
                                          style:UIAlertActionStyleCancel
                                        handler:nil]];
        [self presentViewController:errAlert animated:true completion:nil];
    }
}
%end

// Every named getter (bodyFont, title1Font, ...) dispatches to one of these five
// methods, the only ones that actually build a UIFont; remapping here covers all.
%hook TFNUIDefaultFontGroup
- (UIFont*)fontOfSize:(CGFloat)size {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
- (UIFont*)mediumFontOfSize:(CGFloat)size {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
- (UIFont*)boldFontOfSize:(CGFloat)size {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
- (UIFont*)heavyFontOfSize:(CGFloat)size {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
- (UIFont*)monospacedDigitFontOfSize:(CGFloat)size weight:(CGFloat)weight {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
%end

// X 12.9's newer SwiftUI and timeline surfaces resolve fonts through
// XFontCatalog instead of TFNUIDefaultFontGroup. Remap every public catalog
// output while leaving the original font in place when no valid custom face is
// selected.
%hook XFontCatalog
+ (UIFont*)fontForToken:(NSInteger)token {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
+ (UIFont*)customFontOfSize:(CGFloat)size
                    weight:(NSInteger)weight
     scalesWithDynamicType:(BOOL)scalesWithDynamicType {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
+ (UIFont*)spoofingResistantUsernameFontForToken:(NSInteger)token {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
+ (UIFont*)monospaceFixedFontOfSize:(CGFloat)size {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
+ (UIFont*)contentFontWithOffset:(CGFloat)offset weight:(NSInteger)weight {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
+ (UIFont*)tabularDigitsFontOfSize:(CGFloat)size weight:(CGFloat)weight {
    UIFont* origFont = %orig;
    return remapFont(origFont);
}
%end
