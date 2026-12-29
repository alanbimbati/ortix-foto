import 'package:aves/model/device.dart';
import 'package:aves/theme/icons.dart';
import 'package:aves/theme/styles.dart';
import 'package:aves/widgets/about/policy_page.dart';
import 'package:aves/widgets/common/basic/link_chip.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:aves/ortix/logo.dart';
import 'package:aves/ortix/testi.dart';
import 'package:material_ui/material_ui.dart';

class AppReference extends StatelessWidget {
  static const avesGithub = 'https://github.com/deckerst/aves';
  static const avesFaq = '$avesGithub/wiki/FAQ';

  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          _buildAvesLine(context),
          const SizedBox(height: 16),
          Wrap(
            alignment: .center,
            spacing: 16,
            crossAxisAlignment: .center,
            children: AppReference.buildLinks(context),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              t(
                context,
                'Ortix Foto è una versione modificata e più piccola di Aves.\nCopyright © 2020 Thibault Deckers e contributori. Tutti i diritti riservati.\nLicenza BSD a 3 clausole. L\'autore di Aves non è legato a Ortix Foto e non la sostiene.',
                'Ortix Foto is a modified, smaller version of Aves.\nCopyright © 2020 Thibault Deckers and contributors. All rights reserved.\nBSD 3-Clause licence. The author of Aves is not affiliated with Ortix Foto and does not endorse it.',
              ),
              textAlign: .center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvesLine(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final appName = context.l10n.appName;
    const fontSize = 20.0;
    final appTitleStyle = AStyles.appNameStyle(context, appName).copyWith(
      fontSize: fontSize,
      fontWeight: .normal,
    );

    return Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        OrtixLogo(
          size: textScaler.scale(fontSize) * 1.3,
        ),
        Text(
          appName,
          style: appTitleStyle,
        ),
        Text(
          device.packageVersion,
          style: appTitleStyle,
        ),
      ],
    );
  }

  static List<Widget> buildLinks(BuildContext context) {
    final l10n = context.l10n;
    return [
      const LinkChip(
        leading: Icon(
          AIcons.github,
          size: 24,
        ),
        text: 'Aves',
        urlString: AppReference.avesGithub,
      ),
      LinkChip(
        leading: const Icon(
          AIcons.legal,
          size: 22,
        ),
        text: l10n.aboutLinkLicense,
        onTap: () => showLicensePage(context: context, applicationName: l10n.appName, applicationVersion: device.packageVersion),
      ),
      LinkChip(
        leading: const Icon(
          AIcons.privacy,
          size: 22,
        ),
        text: l10n.aboutLinkPolicy,
        onTap: () => _goToPolicyPage(context),
      ),
    ];
  }

  static void _goToPolicyPage(BuildContext context) {
    Navigator.maybeOf(context)?.push(
      MaterialPageRoute(
        settings: const RouteSettings(name: PolicyPage.routeName),
        builder: (context) => const PolicyPage(),
      ),
    );
  }
}
