import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const SESSION_BUS_NAME = 'org.gnome.SessionManager';
const SESSION_OBJECT_PATH = '/org/gnome/SessionManager';
const SESSION_IFACE = 'org.gnome.SessionManager';
const CLIENT_IFACE = 'org.gnome.SessionManager.Client';
const CLIENT_PRIVATE_IFACE = 'org.gnome.SessionManager.ClientPrivate';
const SHELL_APP_IDS = new Set(['org.gnome.Shell.desktop', 'org.gnome.Shell']);

export default class EonSessionFixExtension extends Extension {
    enable() {
        this._destroyed = false;
        this._clientSubs = new Map();
        this._managerSubs = [];

        this._managerSubs.push(
            Gio.DBus.session.signal_subscribe(
                SESSION_BUS_NAME,
                SESSION_IFACE,
                'ClientAdded',
                SESSION_OBJECT_PATH,
                null,
                Gio.DBusSignalFlags.NONE,
                (_conn, _sender, _path, _iface, _signal, params) => {
                    try {
                        const [clientPath] = params.deepUnpack();
                        this._inspectClient(clientPath);
                    } catch (e) {
                        console.error(`[eon-session-fix] ClientAdded error: ${e.message}`);
                    }
                }
            )
        );

        this._managerSubs.push(
            Gio.DBus.session.signal_subscribe(
                SESSION_BUS_NAME,
                SESSION_IFACE,
                'ClientRemoved',
                SESSION_OBJECT_PATH,
                null,
                Gio.DBusSignalFlags.NONE,
                (_conn, _sender, _path, _iface, _signal, params) => {
                    try {
                        const [clientPath] = params.deepUnpack();
                        this._unwatchClient(clientPath);
                    } catch (e) {
                        console.error(`[eon-session-fix] ClientRemoved error: ${e.message}`);
                    }
                }
            )
        );

        this._scanExistingClients();
    }

    disable() {
        this._destroyed = true;

        for (const subId of this._managerSubs)
            Gio.DBus.session.signal_unsubscribe(subId);
        this._managerSubs = [];

        for (const subId of this._clientSubs.values())
            Gio.DBus.session.signal_unsubscribe(subId);
        this._clientSubs.clear();
    }

    _scanExistingClients() {
        Gio.DBus.session.call(
            SESSION_BUS_NAME,
            SESSION_OBJECT_PATH,
            SESSION_IFACE,
            'GetClients',
            null,
            new GLib.VariantType('(ao)'),
            Gio.DBusCallFlags.NONE,
            -1,
            null,
            (conn, res) => {
                if (this._destroyed)
                    return;
                try {
                    const [clients] = conn.call_finish(res).deepUnpack();
                    for (const clientPath of clients)
                        this._inspectClient(clientPath);
                } catch (e) {
                    console.error(`[eon-session-fix] GetClients failed: ${e.message}`);
                }
            }
        );
    }

    _inspectClient(clientPath) {
        if (this._destroyed || !clientPath || this._clientSubs.has(clientPath))
            return;

        Gio.DBus.session.call(
            SESSION_BUS_NAME,
            clientPath,
            CLIENT_IFACE,
            'GetAppId',
            null,
            new GLib.VariantType('(s)'),
            Gio.DBusCallFlags.NONE,
            -1,
            null,
            (conn, res) => {
                if (this._destroyed)
                    return;
                try {
                    const [appId] = conn.call_finish(res).deepUnpack();
                    if (SHELL_APP_IDS.has(appId))
                        this._watchClient(clientPath);
                } catch {
                    // Client may already have unregistered.
                }
            }
        );
    }

    _watchClient(clientPath) {
        if (this._destroyed || this._clientSubs.has(clientPath))
            return;

        const subId = Gio.DBus.session.signal_subscribe(
            SESSION_BUS_NAME,
            CLIENT_PRIVATE_IFACE,
            null,
            clientPath,
            null,
            Gio.DBusSignalFlags.NONE,
            (_conn, _sender, objectPath, _iface, signalName, _params) => {
                if (signalName === 'QueryEndSession' || signalName === 'EndSession') {
                    this._respondEndSession(objectPath);
                } else if (signalName === 'Stop') {
                    GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
                        try {
                            global.context.terminate();
                        } catch {
                            // Ignore if already shutting down.
                        }
                        return GLib.SOURCE_REMOVE;
                    });
                }
            }
        );

        this._clientSubs.set(clientPath, subId);
    }

    _unwatchClient(clientPath) {
        const subId = this._clientSubs.get(clientPath);
        if (subId !== undefined) {
            Gio.DBus.session.signal_unsubscribe(subId);
            this._clientSubs.delete(clientPath);
        }
    }

    _respondEndSession(clientPath) {
        Gio.DBus.session.call(
            SESSION_BUS_NAME,
            clientPath,
            CLIENT_PRIVATE_IFACE,
            'EndSessionResponse',
            new GLib.Variant('(bs)', [true, '']),
            null,
            Gio.DBusCallFlags.NONE,
            -1,
            null,
            (conn, res) => {
                try {
                    conn.call_finish(res);
                } catch (e) {
                    console.error(`[eon-session-fix] EndSessionResponse failed: ${e.message}`);
                }
            }
        );
    }
}
