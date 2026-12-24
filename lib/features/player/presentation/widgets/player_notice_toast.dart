import 'package:flutter/widgets.dart';
import 'package:troona/core/extensions/context_ext.dart';
import 'package:troona/features/player/presentation/bloc/player/player_bloc.dart';
import 'package:troona/shared/widgets/app_toast.dart';

/// Shows [notice] as a toast, when it is one.
void showPlayerNotice(BuildContext context, PlayerNotice notice) {
  final l10n = context.l10n;
  switch (notice) {
    case TrackUnplayable(:final title?):
      AppToast.show(context, l10n.playerCantPlay(title));
    case TrackUnplayable():
      AppToast.show(context, l10n.playerCantPlayUnknown);
    case TrackQueued():
      // The action that queued it already said so.
      return;
  }
}
