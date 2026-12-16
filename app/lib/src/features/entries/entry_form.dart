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
}
