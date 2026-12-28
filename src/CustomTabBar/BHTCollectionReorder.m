#import "BHTCollectionReorder.h"

@interface BHTCollectionReorder : NSObject <UICollectionViewDragDelegate, UICollectionViewDropDelegate>
@end

@implementation BHTCollectionReorder

- (NSArray<UIDragItem*>*)collectionView:(UICollectionView*)collection
            itemsForBeginningDragSession:(id<UIDragSession>)session
                             atIndexPath:(NSIndexPath*)path {
    if (session.items.count || ![collection.dataSource collectionView:collection canMoveItemAtIndexPath:path]) {
        return @[];
    }
    session.localContext = collection;
    UIDragItem* item = [[UIDragItem alloc] initWithItemProvider:[NSItemProvider new]];
    item.localObject = path;
    return @[item];
}

- (NSArray<UIDragItem*>*)collectionView:(UICollectionView*)collection
             itemsForAddingToDragSession:(id<UIDragSession>)session
                             atIndexPath:(NSIndexPath*)path
                                   point:(CGPoint)point {
    return @[];
}

- (BOOL)collectionView:(UICollectionView*)collection
    dragSessionIsRestrictedToDraggingApplication:(id<UIDragSession>)session {
    return YES;
}

- (BOOL)collectionView:(UICollectionView*)collection canHandleDropSession:(id<UIDropSession>)session {
    return session.localDragSession.localContext == collection && session.items.count == 1;
}

- (UICollectionViewDropProposal*)collectionView:(UICollectionView*)collection
                          dropSessionDidUpdate:(id<UIDropSession>)session
                      withDestinationIndexPath:(NSIndexPath*)destination {
    if (![self collectionView:collection canHandleDropSession:session] ||
        (destination && destination.item < [collection numberOfItemsInSection:0] &&
         ![collection.dataSource collectionView:collection canMoveItemAtIndexPath:destination])) {
        return [[UICollectionViewDropProposal alloc] initWithDropOperation:UIDropOperationForbidden];
    }
    return [[UICollectionViewDropProposal alloc] initWithDropOperation:UIDropOperationMove
        intent:UICollectionViewDropIntentInsertAtDestinationIndexPath];
}

- (void)collectionView:(UICollectionView*)collection
    performDropWithCoordinator:(id<UICollectionViewDropCoordinator>)coordinator {
    if (![self collectionView:collection canHandleDropSession:coordinator.session] ||
        coordinator.proposal.operation != UIDropOperationMove || coordinator.items.count != 1) return;
    id<UICollectionViewDropItem> item = coordinator.items.firstObject;
    NSIndexPath* source = item.sourceIndexPath;
    NSInteger count = [collection numberOfItemsInSection:0];
    if (!source || source.section || source.item >= count ||
        ![collection.dataSource collectionView:collection canMoveItemAtIndexPath:source]) return;
    NSIndexPath* target = coordinator.destinationIndexPath;
    if (!target || target.item >= count) target = [NSIndexPath indexPathForItem:count - 1 inSection:0];
    if (target.section || ![collection.dataSource collectionView:collection canMoveItemAtIndexPath:target]) return;
    if (![source isEqual:target]) {
        [collection performBatchUpdates:^{
            [collection.dataSource collectionView:collection moveItemAtIndexPath:source toIndexPath:target];
            [collection moveItemAtIndexPath:source toIndexPath:target];
        } completion:nil];
    }
    [coordinator dropItem:item.dragItem toItemAtIndexPath:target];
}
@end

void BHTEnableCollectionReordering(UICollectionView* collection) {
    static BHTCollectionReorder* delegate;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ delegate = [BHTCollectionReorder new]; });
    collection.dragDelegate = delegate;
    collection.dropDelegate = delegate;
    collection.dragInteractionEnabled = YES;
}
