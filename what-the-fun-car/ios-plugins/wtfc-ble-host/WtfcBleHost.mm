#import <Foundation/Foundation.h>
#import "WtfcPeripheral-Swift.h"
#include "core/config/engine.h"
#include "core/object/class_db.h"

class WtfcBleHost : public Object {
    GDCLASS(WtfcBleHost, Object)

    WtfcPeripheral *peripheral = [WtfcPeripheral new];

    static PackedByteArray bytes(NSData *data) {
        PackedByteArray packet;
        if (data) {
            packet.resize(data.length);
            [data getBytes:packet.ptrw() length:data.length];
        }
        return packet;
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("start", "code"), &WtfcBleHost::start);
        ClassDB::bind_method(D_METHOD("stop"), &WtfcBleHost::stop);
        ClassDB::bind_method(D_METHOD("pollUpdate"), &WtfcBleHost::poll_update);
        ClassDB::bind_method(D_METHOD("takeCommand", "connection_id"), &WtfcBleHost::take_command);
        ClassDB::bind_method(D_METHOD("publishState", "packet"), &WtfcBleHost::publish_state);
    }

public:
    void start(const String &code) {
        [peripheral start:[NSString stringWithUTF8String:code.utf8().get_data()]];
    }

    void stop() {
        [peripheral stop];
    }

    Dictionary poll_update() const {
        Dictionary update;
        if ([peripheral pollUpdate]) {
            update["status"] = String::utf8(peripheral.status.UTF8String);
            update["connection_id"] = peripheral.connectionID;
            if (NSData *control = peripheral.control) {
                update["packet"] = bytes(control);
                update["age_ms"] = peripheral.ageMillis;
            }
        }
        return update;
    }

    PackedByteArray take_command(int64_t connection_id) {
        return bytes([peripheral takeCommand:connection_id]);
    }

    void publish_state(const PackedByteArray &packet) {
        [peripheral publishState:[NSData dataWithBytes:packet.ptr() length:packet.size()]];
    }
};

static WtfcBleHost *host;

void initialize_wtfc_ble_host() {
    ClassDB::register_abstract_class<WtfcBleHost>();
    host = memnew(WtfcBleHost);
    Engine::get_singleton()->add_singleton(Engine::Singleton("WtfcBleHost", host));
}

void deinitialize_wtfc_ble_host() {
    host->stop();
    Engine::get_singleton()->remove_singleton("WtfcBleHost");
    memdelete(host);
}
