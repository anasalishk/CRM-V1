import 'package:flutter/material.dart';

/// What to show for a WhatsApp message whose content never reached the CRM.
class ContentNote {
  final IconData icon;
  final String title;
  final String? detail;
  const ContentNote(this.icon, this.title, [this.detail]);
}

const _seeOnPhone = 'Poora message WhatsApp phone app mein dikhega';

const _notes = <String, ContentNote>{
  'image': ContentNote(Icons.photo_camera_rounded, 'Photo'),
  'video': ContentNote(Icons.videocam_rounded, 'Video'),
  'audio': ContentNote(Icons.mic_rounded, 'Voice message'),
  'voice': ContentNote(Icons.mic_rounded, 'Voice message'),
  'document': ContentNote(Icons.description_rounded, 'Document'),
  'sticker':
      ContentNote(Icons.emoji_emotions_rounded, 'Sticker', _seeOnPhone),
  'location': ContentNote(Icons.location_on_rounded, 'Location', _seeOnPhone),
  'contacts': ContentNote(Icons.person_rounded, 'Contact card', _seeOnPhone),
  'contact': ContentNote(Icons.person_rounded, 'Contact card', _seeOnPhone),
  'order': ContentNote(Icons.shopping_bag_rounded, 'Order', _seeOnPhone),
  'product': ContentNote(Icons.shopping_bag_rounded, 'Product', _seeOnPhone),
  'poll': ContentNote(Icons.poll_rounded, 'Poll', _seeOnPhone),
  'poll_creation': ContentNote(Icons.poll_rounded, 'Poll', _seeOnPhone),
  'poll_update': ContentNote(Icons.poll_rounded, 'Poll ka vote', _seeOnPhone),
  'reaction': ContentNote(Icons.add_reaction_rounded, 'Reaction', _seeOnPhone),
  'template': ContentNote(
      Icons.dashboard_customize_rounded, 'Template message', _seeOnPhone),
  'interactive': ContentNote(
      Icons.smart_button_rounded, 'Button wala message', _seeOnPhone),
  'button': ContentNote(Icons.smart_button_rounded, 'Button reply'),
  'interactive reply': ContentNote(Icons.smart_button_rounded, 'Button reply'),
  'form submitted':
      ContentNote(Icons.fact_check_rounded, 'Customer ne form bhar diya'),
  'revoke':
      ContentNote(Icons.block_rounded, 'Message delete kar diya gaya'),
  'edit': ContentNote(Icons.edit_rounded, 'Message edit hua', _seeOnPhone),
  'system': ContentNote(Icons.info_rounded, 'WhatsApp account update',
      'Customer ke number ya account mein kuch badla hai'),
  'ephemeral': ContentNote(
      Icons.timelapse_rounded, 'Disappearing message', _seeOnPhone),
  'request_welcome':
      ContentNote(Icons.waving_hand_rounded, 'Customer ne chat kholi'),
};

/// Meta itself reports polls, view-once media and brand-new formats as
/// "unsupported", without saying which one it was.
const _unknown = ContentNote(
  Icons.phone_android_rounded,
  'Ye message sirf WhatsApp app mein khulega',
  'Poll, view-once photo ya naya format ho sakta hai',
);

final _unsupported =
    RegExp(r'^\[Unsupported message type:\s*([^\]]*)\]$', caseSensitive: false);
final _bracketed = RegExp(r'^\[([a-z_ ]+)\]$', caseSensitive: false);

/// The server saves "[Unsupported message type: contacts]" or "[image]" when
/// there is no text to store. Returns null for anything a person typed.
ContentNote? noteFor(String? text) {
  final t = text?.trim() ?? '';
  if (!t.startsWith('[')) return null;
  final u = _unsupported.firstMatch(t);
  if (u != null) return _notes[u.group(1)!.trim().toLowerCase()] ?? _unknown;
  final b = _bracketed.firstMatch(t);
  if (b == null) return null;
  final type = b.group(1)!.trim().toLowerCase();
  if (type == 'unsupported' || type == 'unknown') return _unknown;
  return _notes[type];
}
