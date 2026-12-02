import efsw.Efsw;
import efsw.EfswAction;
import sys.FileSystem;
import sys.io.File;
import sys.thread.Deque;
import sys.thread.Thread;

/**
 * Checks the bindings: a folder is watched, files are created, modified,
 * renamed and deleted in it and in a subfolder, and each change must come
 * as an event. Prints `OK` or the missing events, exits with 1 on failure.
 *
 * Build and run (from this folder): haxe build.hxml && ./out/Test
 */
class Test {

    static final received = new Deque<String>();

    static function main() {

        final root = Sys.args().length > 0 ? Sys.args()[0] : FileSystem.absolutePath('work');
        if (!FileSystem.exists(root)) FileSystem.createDirectory(root);
        final sub = root + '/sub';
        if (!FileSystem.exists(sub)) FileSystem.createDirectory(sub);
        for (name in ['a.txt', 'b.txt', 'sub/c.txt']) {
            if (FileSystem.exists(root + '/' + name)) FileSystem.deleteFile(root + '/' + name);
        }

        final id = Efsw.addWatch(root, true);
        if (id <= 0) {
            Sys.println('addWatch failed: $id ' + Efsw.lastError());
            Sys.exit(1);
        }
        final again = Efsw.addWatch(root, true);
        Sys.println('same folder again: $again (expected ' + (efsw.EfswError.FILE_REPEATED : Int) + ')');

        // The events are waited for on a thread of their own, as an app would
        var running = true;
        final thread = Thread.create(() -> {
            final ids:Array<Int> = [];
            final actions:Array<Int> = [];
            final dirs:Array<String> = [];
            final names:Array<String> = [];
            final olds:Array<String> = [];
            while (running) {
                if (!Efsw.waitEvents(-1)) continue;
                ids.resize(0); actions.resize(0); dirs.resize(0); names.resize(0); olds.resize(0);
                final count = Efsw.pollEvents(ids, actions, dirs, names, olds);
                for (i in 0...count) {
                    final action = switch (actions[i] : EfswAction) {
                        case ADD: 'add';
                        case DELETE: 'delete';
                        case MODIFIED: 'modified';
                        case MOVED: 'moved';
                    }
                    received.add('$action ' + names[i] + (olds[i] != '' ? ' from ' + olds[i] : '') + ' in ' + dirs[i] + (ids[i] == id ? '' : ' (watch ' + ids[i] + ')'));
                }
            }
        });

        // Collections forced on another thread all along: the thread parked
        // in waitEvents must never hold them (it is out of the GC there)
        var collecting = true;
        var slowest = 0.0;
        var collections = 0;
        Thread.create(() -> {
            while (collecting) {
                final start = haxe.Timer.stamp();
                cpp.vm.Gc.run(true);
                final spent = haxe.Timer.stamp() - start;
                if (spent > slowest) slowest = spent;
                collections++;
                Sys.sleep(0.01);
            }
        });

        Sys.sleep(0.3);
        File.saveContent(root + '/a.txt', 'one');
        Sys.sleep(0.3);
        File.saveContent(root + '/a.txt', 'two');
        Sys.sleep(0.3);
        File.saveContent(sub + '/c.txt', 'three');
        Sys.sleep(0.3);
        FileSystem.rename(root + '/a.txt', root + '/b.txt');
        Sys.sleep(0.3);
        FileSystem.deleteFile(root + '/b.txt');
        FileSystem.deleteFile(sub + '/c.txt');
        Sys.sleep(1.0);

        final lines:Array<String> = [];
        while (true) {
            final line = received.pop(false);
            if (line == null) break;
            lines.push(line);
            Sys.println('  ' + line);
        }

        // Stopping: no event after removeWatch
        Efsw.removeWatch(id);
        Sys.sleep(0.2);
        File.saveContent(root + '/a.txt', 'after');
        Sys.sleep(0.6);
        var late = 0;
        while (received.pop(false) != null) late++;
        FileSystem.deleteFile(root + '/a.txt');

        // A watch added and removed while collections go on
        final other = Efsw.addWatch(sub, false);
        Efsw.removeWatch(other);

        running = false;
        Efsw.interrupt();
        collecting = false;
        Sys.sleep(0.05);
        Sys.println('collections: ' + collections + ', slowest ' + Math.round(slowest * 1000) + ' ms');

        final text = lines.join('\n');
        final problems:Array<String> = [];
        inline function expect(what:String, ok:Bool) if (!ok) problems.push(what);
        expect('a.txt created', text.indexOf('add a.txt') >= 0 || text.indexOf('modified a.txt') >= 0);
        expect('a.txt modified', text.indexOf('modified a.txt') >= 0);
        expect('sub/c.txt seen', text.indexOf('c.txt') >= 0 && text.indexOf('/sub/') >= 0);
        expect('rename seen', text.indexOf('moved b.txt from a.txt') >= 0 || (text.indexOf('add b.txt') >= 0 && text.indexOf('delete a.txt') >= 0));
        expect('b.txt deleted', text.indexOf('delete b.txt') >= 0);
        expect('no event after removeWatch (got ' + late + ')', late == 0);
        expect('same folder twice refused', again < 0);
        expect('collections went on (' + collections + ')', collections > 50);
        expect('no collection held by a waiting thread (slowest ' + Math.round(slowest * 1000) + ' ms)', slowest < 0.25);
        if (problems.length == 0) Sys.println('OK');
        else {
            Sys.println('FAILED: ' + problems.join(' / '));
            Sys.exit(1);
        }
    }

}
