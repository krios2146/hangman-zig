const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var da = std.heap.DebugAllocator(.{}).init;
    defer _ = da.deinit();

    const allocator = da.allocator();

    const words_buffer = try std.Io.Dir.cwd().readFileAlloc(io, "words.txt", allocator, std.Io.Limit.limited(1024 * 1024));
    defer allocator.free(words_buffer);

    var iterator = std.mem.splitScalar(u8, words_buffer, '\n');

    var words = std.ArrayList([]const u8).empty;
    defer words.deinit(allocator);

    while (iterator.next()) |word| {
        if (word.len == 0) {
            continue;
        }
        try words.append(allocator, word);
    }

    std.debug.print("Words:\n", .{});

    for (words.items) |word| {
        std.debug.print("{s}\n", .{word});
    }
}
