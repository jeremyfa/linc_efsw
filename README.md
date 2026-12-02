# linc_efsw

Haxe/hxcpp bindings for [efsw](https://github.com/SpartanJ/efsw), a C++ library that watches folders with the notifications of the system: FSEvents on macOS, ReadDirectoryChangesW on Windows, inotify on Linux. Nothing is scanned while nothing changes.

Desktop targets only (macOS, Windows, Linux).

## Use

```haxe
import efsw.Efsw;
import efsw.EfswAction;

final id = Efsw.addWatch('/path/to/folder', true); // recursive
if (id < 0) trace('cannot watch: ' + Efsw.lastError());

// On a thread of your own: efsw queues its events, it never calls Haxe code
sys.thread.Thread.create(() -> {
    final ids = [], actions = [], dirs = [], names = [], oldNames = [];
    while (true) {
        if (!Efsw.waitEvents(-1)) continue;
        Efsw.pollEvents(ids, actions, dirs, names, oldNames);
        // ... hand them to the main thread, then clear the arrays
    }
});
```

- One watcher is shared by the process, on its own thread, created at the first `addWatch`.
- `waitEvents` leaves the GC while it waits: a thread parked there never holds a collection. So do `addWatch` and `removeWatch`, which can take a while (inotify walks the whole tree of a recursive watch). The test checks it with collections forced on another thread.
- `pollEvents` can be called from any Haxe thread. `directories` end with a separator, `names` are relative to them, `oldNames` is set for `EfswAction.MOVED`.
- The same event can come more than once (FSEvents reports a creation and a write together, for instance): treat events as a hint that something changed under a folder, and compare with what you knew.
- `addWatch` on a folder already watched returns `EfswError.FILE_REPEATED`.

## Test

```sh
cd test
haxe build.hxml
./out/Test
```

It watches `test/work`, makes changes in it and checks that each one is reported.

## License

MIT, like efsw (`lib/efsw/LICENSE`).
