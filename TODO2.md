# TODO: Fix Replies Not Showing in Patient Inbox

## Tasks
- [ ] Change inbox updates in ChatService.addMessage from update() to set() to ensure lastMessage is properly updated.
- [ ] Remove seedIfEmpty call from ChatPage to avoid interference with message loading.
- [ ] Test that doctor's replies update patient's inbox lastMessage in real-time.
