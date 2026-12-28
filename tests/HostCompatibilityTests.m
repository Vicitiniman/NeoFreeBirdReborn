@interface BHTAccountRemovalFixture : NSObject
- (void)private_startLoginFlow;
- (BOOL)invalidLoginFlow;
- (void)removeAccount:(id)account source:(NSInteger)source withAccountRemovalCompletionHandler:(void (^)(void))completion;
- (void)legacyRemoveAccount:(id)account withAccountRemovalCompletionHandler:(id)completion;
- (void)wrongRemoveAccount:(id)account source:(id)source withAccountRemovalCompletionHandler:(id)completion;
@end
@implementation BHTAccountRemovalFixture
- (void)private_startLoginFlow {}
- (BOOL)invalidLoginFlow { return NO; }
- (void)removeAccount:(id)account source:(NSInteger)source withAccountRemovalCompletionHandler:(void (^)(void))completion {}
- (void)legacyRemoveAccount:(id)account withAccountRemovalCompletionHandler:(id)completion {}
- (void)wrongRemoveAccount:(id)account source:(id)source withAccountRemovalCompletionHandler:(id)completion {}
@end

static void testHostCompatibility(void) {
    NSCAssert(BHTHostVersionIsSupported(@"12.55", @"55"), @"The audited host build is supported");
    NSCAssert(!BHTHostVersionIsSupported(@"12.55", @"1"), @"An unverified same-version build is rejected");
    NSCAssert(!BHTHostVersionIsSupported(@"12.40.1", @"1"), @"Older private layouts do not inherit the new port");
    NSCAssert(!BHTHostVersionIsSupported(@"12.56", @"55"), @"Future host versions fail closed");
    NSCAssert(!BHTHostVersionIsSupported(nil, @"55"), @"Malformed bundle metadata fails closed");
    Class cls = BHTAccountRemovalFixture.class;
    NSCAssert(BHTAccountLoginEntryMethodIsSupported(class_getInstanceMethod(cls, @selector(private_startLoginFlow))),
              @"The login action accepts no sender in 12.55");
    NSCAssert(!BHTAccountLoginEntryMethodIsSupported(class_getInstanceMethod(cls, @selector(invalidLoginFlow))),
              @"A non-void login entry is rejected");
    NSCAssert(!BHTAccountLoginEntryMethodIsSupported(class_getInstanceMethod(cls,
                  @selector(legacyRemoveAccount:withAccountRemovalCompletionHandler:))),
              @"An action with extra arguments is rejected");
    NSCAssert(!BHTAccountLoginEntryMethodIsSupported(NULL), @"Absent login actions are skipped");
    NSCAssert(BHTAccountRemovalMethodIsSupported(class_getInstanceMethod(cls,
                  @selector(removeAccount:source:withAccountRemovalCompletionHandler:))),
              @"Current logout takes account, integer source and completion block");
    NSCAssert(!BHTAccountRemovalMethodIsSupported(class_getInstanceMethod(cls,
                  @selector(legacyRemoveAccount:withAccountRemovalCompletionHandler:))),
              @"The old logout ABI is rejected");
    NSCAssert(!BHTAccountRemovalMethodIsSupported(class_getInstanceMethod(cls,
                  @selector(wrongRemoveAccount:source:withAccountRemovalCompletionHandler:))),
              @"An object source argument is not an NSInteger");
    NSCAssert(!BHTAccountRemovalMethodIsSupported(NULL), @"A missing method is never hooked");
}
