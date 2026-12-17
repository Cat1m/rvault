import '../../rust/api/types.dart';

class EntryForm {
  const EntryForm({
    this.title = '',
    this.username = '',
    this.password = '',
    this.urls = '',
    this.tags = '',
    this.notes = '',
    this.totpUri = '',
    this.favorite = false,
    this.isSecureNote = false,
    this.hasPassword = false,
    this.hasTotp = false,
    this.clearPassword = false,
    this.clearTotp = false,
    this.customFields = const [],
  });

  final String title;
  final String username;
  final String password;
  final String urls;
  final String tags;
  final String notes;
  final String totpUri;
  final bool favorite;
  final bool isSecureNote;
  final bool hasPassword;
  final bool hasTotp;
  final bool clearPassword;
  final bool clearTotp;
  final List<CustomFieldInput> customFields;
}
