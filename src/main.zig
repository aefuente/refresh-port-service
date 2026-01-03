const std = @import("std");
const refresh_port_service = @import("refresh_port_service");
const assert = std.debug.assert;

const portFilePath = "/tmp/gluetun/forwarded_port";
const endpointUrl = "http://127.0.0.1:6443/api/v2/auth/login";

const AuthenticationResponse = struct {
    status: []u8
};

pub fn main() !void {
    var debug_allocator: std.heap.DebugAllocator(.{}) = .init;
    defer assert(debug_allocator.deinit() == .ok);
    const gpa = debug_allocator.allocator();

    const username = std.posix.getenv("torrent_username") orelse return error.NoUsername;
    const password = std.posix.getenv("torrent_password") orelse return error.NoPassword;

    var read_buffer: [6]u8 = undefined;
    const portFile = try std.fs.openFileAbsolute(portFilePath, .{.mode = .read_only});
    var reader = portFile.reader(&read_buffer);
    while (reader.interface.takeByte()) |_|  {
    } else |err | switch (err) {
        error.EndOfStream => {
        },
        else => {
            return err;
        }
    }

    //const port = read_buffer[0..reader.pos-1];

    const body = try std.fmt.allocPrint(gpa, "{{\"username\": \"{s}\", \"password\": \"{s}\"}}", .{username, password});

    defer gpa.free(body);

    var client = std.http.Client{.allocator = gpa};
    defer client.deinit();
    const uri = try std.Uri.parse(endpointUrl);

    var writer = std.Io.Writer.Allocating.init(gpa);
    defer writer.deinit();

    const res = try client.fetch(.{ .method = .POST, .payload = body, .location = .{ .uri = uri}, .response_writer = &writer.writer});
    if (res.status != std.http.Status.ok) {
        return error.BadStatusCode;
    }

    const response_body = writer.written();
    var parsed = try std.json.parseFromSlice(AuthenticationResponse, gpa, response_body, .{});
    defer parsed.deinit();

}

