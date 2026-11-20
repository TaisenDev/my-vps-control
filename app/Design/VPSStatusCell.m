#import "VPSStatusCell.h"
#import "VPSPalette.h"

@interface VPSStatusCell ()
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *descriptionLabel;
@end

@implementation VPSStatusCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (!self) return nil;
    VPSStyleCell(self);
    _nameLabel = [self makeLabel];
    _descriptionLabel = [self makeLabel];
    NSDictionary *views = @{@"name":_nameLabel, @"detail":_descriptionLabel};
    [self.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[name]-18-|" options:0 metrics:nil views:views]];
    [self.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[detail]-18-|" options:0 metrics:nil views:views]];
    [self.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-13-[name]-4-[detail]-13-|" options:0 metrics:nil views:views]];
    self.isAccessibilityElement = YES;
    return self;
}

- (UILabel *)makeLabel {
    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.numberOfLines = 0;
    [self.contentView addSubview:label];
    return label;
}

- (void)showTitle:(NSString *)title detail:(NSString *)detail status:(NSString *)status color:(UIColor *)color {
    self.nameLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    self.nameLabel.textColor = VPSTextColor();
    self.nameLabel.text = title;
    NSMutableArray *parts = [NSMutableArray array];
    if (status.length) [parts addObject:status];
    if (detail.length) [parts addObject:detail];
    NSString *line = [parts componentsJoinedByString:@" · "];
    NSMutableAttributedString *subtitle = [[NSMutableAttributedString alloc] initWithString:line attributes:@{
        NSFontAttributeName: [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote],
        NSForegroundColorAttributeName: VPSMutedColor()
    }];
    if (status.length && color) {
        [subtitle addAttribute:NSForegroundColorAttributeName value:color range:NSMakeRange(0, status.length)];
    }
    self.descriptionLabel.attributedText = subtitle;
    self.accessibilityLabel = detail.length ? [NSString stringWithFormat:@"%@, %@", title, detail] : title;
    self.accessibilityValue = status;
}

@end
