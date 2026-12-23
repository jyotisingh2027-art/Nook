/**
 * Creates the "Nook feedback" Google Form in your own Google account.
 *
 * How to use:
 *   1. Open https://script.google.com and click "New project".
 *   2. Delete what's in the editor, paste this whole file, click Save.
 *   3. Click Run (with "createNookFeedbackForm" selected) and allow access when Google asks.
 *   4. Open "Execution log" at the bottom: it shows the form's share link and edit link.
 *
 * Running it again makes a second form, so run it once.
 */
function createNookFeedbackForm() {
  var form = FormApp.create('Nook feedback');
  form.setDescription(
    'Thanks for trying Nook, the cozy winter scene for your Mac desktop. ' +
    'It takes under a minute. Only the first question is required.');
  form.setCollectEmail(false);
  form.setLimitOneResponsePerUser(false);   // no Google sign-in needed to answer
  form.setAllowResponseEdits(false);
  form.setProgressBar(false);
  form.setConfirmationMessage(
    'Thank you! Your feedback helps make Nook cozier. ❄️');

  form.addScaleItem()
      .setTitle('How much are you enjoying Nook?')
      .setBounds(1, 5)
      .setLabels('Not really', 'I love it')
      .setRequired(true);

  form.addCheckboxItem()
      .setTitle('What\'s your favourite part of Nook?')
      .setHelpText('Pick as many as you like.')
      .setChoiceValues([
        'Snow piling up on windows and the Dock',
        'Winter visitors (reindeer, bunnies, snow shoveller, snow plough)',
        'Decorations',
        'Wallpapers',
        'Catch the Gift',
        'Snowball Fight',
        'Ski Run',
        'New Year fireworks'
      ]);

  form.addScaleItem()
      .setTitle('How likely are you to recommend Nook to a friend?')
      .setBounds(0, 10)
      .setLabels('Not likely', 'Very likely');

  form.addMultipleChoiceItem()
      .setTitle('How did you hear about Nook?')
      .setChoiceValues(['A friend', 'Social media', 'The Nook website', 'Searching online'])
      .showOtherOption(true);

  form.addParagraphTextItem()
      .setTitle('Anything you\'d like to tell us?')
      .setHelpText('Ideas, things you love, anything that felt off. Write whatever you like.');

  // Newer Google accounts make forms "unpublished" until published.
  try { form.setPublished(true); } catch (e) { /* older accounts: already live */ }

  var shareLink = form.getPublishedUrl();
  try { shareLink = form.shortenFormUrl(shareLink); } catch (e) {}

  Logger.log('Share link (paste this back to Claude): ' + shareLink);
  Logger.log('Edit link (for you only): ' + form.getEditUrl());
}
