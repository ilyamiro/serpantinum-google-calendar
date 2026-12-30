# Google Calendar

Your Google Calendar in a large window on [Serpantinum](https://github.com/ilyamiro/serpantinum), with your next event in the bar.

- Day, week, month, year and schedule views, and a search
- Click or drag on a free slot to add an event, drag events to move them or make them longer
- Repeating events, guests, Google Meet, colours and reminders
- Answer invitations and join calls from the event
- The shell's own calendar popup shows which days have events, and a click on a day opens it in the window

![Google Calendar](preview.png)

## Install

```sh
serpantinum plugin install serpantinum.google-calendar
```

It needs Serpantinum 2.8.3 or newer and `python3`. The buttons that copy a link use `wl-copy`.

Add **Google Calendar** to the bar and click it, or open it from the launcher. The first time, the window shows how to connect: Google wants every app to have its own key, so you make a free one on Google's page, give it to the plugin and sign in in your browser. This takes about two minutes.

Press `?` in the window to see the keyboard shortcuts.

## Commands

```sh
serpantinum plugin window serpantinum.google-calendar calendar toggle
```

## Privacy

The plugin talks only to Google, with your own key. It can see and change the events in your calendars, and see the list of your calendars. When you add, change or delete an event with guests, it asks whether Google should email them. Answering an invitation always tells the organizer.

Your key and the sign-in are kept in `~/.local/share/serpantinum/plugin-data/serpantinum.google-calendar`, and a copy of your events in `~/.cache/serpantinum`. Only your user can read them. Signing out in the window removes the sign-in and the events from this computer, and keeps your key for the next time.

It asks for the permission to run programs, for `python3`, and for internet access, for Google.

## The calendar popup

The days with events are added while the plugin is on. Turn off **Show events in the calendar popup** in its settings, or the plugin itself, to get the original popup back.

Google Calendar is a trademark of Google LLC. This plugin is not made by Google.
