import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class EmailAttachmentIndicator extends StatelessWidget {
  final ImagePaths imagePaths;
  final EdgeInsetsGeometry padding;

  const EmailAttachmentIndicator({
    super.key,
    required this.imagePaths,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: SvgPicture.asset(
        imagePaths.icAttachment,
        colorFilter: AppColor.steelGray200.asFilter(),
        width: 20,
        height: 20,
      ),
    );
  }
}
