///|
extern "js" fn read_request(path : String) -> String? =
  #| path => {
  #|   const fs = process.getBuiltinModule("fs");
  #|   try {
  #|     const fd = fs.openSync(path, "r");
  #|     try {
  #|       const info = fs.fstatSync(fd);
  #|       if (!info.isFile() || info.size > 16000000) return undefined;
  #|       const bytes = fs.readFileSync(fd);
  #|       if (bytes.length > 16000000) return undefined;
  #|       return new TextDecoder("utf-8", {fatal:true}).decode(bytes);
  #|     } finally { fs.closeSync(fd); }
  #|   } catch { return undefined; }
  #| }

///|
extern "js" fn exit_code(code : Int32) -> Unit =
  #| code => {process.exitCode = code;}

///|
fn run() -> Json raise @core.AlignmentError {
  let args = @env.args()
  if args.length() != 3 {
    raise @core.Invalid("usage: request.json")
  }
  guard read_request(args[2]) is Some(text) else {
    raise @core.Invalid("expected a UTF-8 regular input file of at most 16 MB")
  }
  let input = @json.parse(text) catch {
    _ => raise @core.Invalid("invalid JSON input")
  }
  @core.run_request(input)
}

///|
fn main {
  println(run().stringify()) catch {
    error => {
      println(
        Json::object({
          "ok": Json(false),
          "error": Json(error.code()),
          "message": Json(error.message()),
        }).stringify(),
      )
      exit_code(if error.code() == "invalid" { 2 } else { 1 })
    }
  }
}
