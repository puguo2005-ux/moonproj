///|
/// Generic Well-Known Text (WKT1 / WKT2) AST node.
#derive(Debug, Eq)
pub(all) enum WktNode {
  Node(String, Array[WktNode])
  Str(String)
  Num(Double)
  Ident(String)
}

///|
priv enum WktToken {
  Word(String)
  Quoted(String)
  Number(Double)
  LBracket
  RBracket
  Comma
  Eof
}

///|
fn is_ws(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}

///|
fn is_digit(c : Char) -> Bool {
  let code = c.to_int()
  code >= 48 && code <= 57
}

///|
fn is_word_start(c : Char) -> Bool {
  let code = c.to_int()
  (code >= 65 && code <= 90) || (code >= 97 && code <= 122) || c == '_'
}

///|
fn is_word_char(c : Char) -> Bool {
  is_word_start(c) || is_digit(c) || c == '-'
}

///|
fn tokenize_wkt(input : String) -> Array[WktToken] raise @types.ProjError {
  let chars : Array[Char] = []
  for c in input {
    chars.push(c)
  }
  let n = chars.length()
  let tokens : Array[WktToken] = []
  let mut i = 0
  while i < n {
    let c = chars[i]
    if is_ws(c) {
      i = i + 1
    } else if c == '[' || c == '(' {
      tokens.push(WktToken::LBracket)
      i = i + 1
    } else if c == ']' || c == ')' {
      tokens.push(WktToken::RBracket)
      i = i + 1
    } else if c == ',' {
      tokens.push(WktToken::Comma)
      i = i + 1
    } else if c == '"' {
      i = i + 1
      let buf = StringBuilder()
      let mut closed = false
      while i < n {
        if chars[i] == '"' {
          if i + 1 < n && chars[i + 1] == '"' {
            // ISO 19162 escaped quote ""
            buf.write_char('"')
            i = i + 2
          } else {
            closed = true
            i = i + 1
            break
          }
        } else {
          buf.write_char(chars[i])
          i = i + 1
        }
      }
      if !closed {
        raise @types.ProjError::ParseError("unterminated WKT string literal")
      }
      tokens.push(WktToken::Quoted(buf.to_string()))
    } else if is_digit(c) || c == '-' || c == '+' || c == '.' {
      let buf = StringBuilder()
      while i < n {
        let ch = chars[i]
        if is_digit(ch) ||
          ch == '.' ||
          ch == 'e' ||
          ch == 'E' ||
          ch == '+' ||
          ch == '-' {
          buf.write_char(ch)
          i = i + 1
        } else {
          break
        }
      }
      let raw = buf.to_string()
      let val = @string.parse_double(raw) catch {
        _ => raise @types.ProjError::ParseError("invalid WKT number: \{raw}")
      }
      tokens.push(WktToken::Number(val))
    } else if is_word_start(c) {
      let buf = StringBuilder()
      while i < n && is_word_char(chars[i]) {
        buf.write_char(chars[i])
        i = i + 1
      }
      tokens.push(WktToken::Word(buf.to_string()))
    } else {
      raise @types.ProjError::ParseError("unexpected character in WKT: \{c}")
    }
  }
  tokens.push(WktToken::Eof)
  tokens
}

///|
fn parse_node_at(
  tokens : Array[WktToken],
  pos : Ref[Int32],
) -> WktNode raise @types.ProjError {
  match tokens[pos.val] {
    WktToken::Quoted(s) => {
      pos.val = pos.val + 1
      WktNode::Str(s)
    }
    WktToken::Number(v) => {
      pos.val = pos.val + 1
      WktNode::Num(v)
    }
    WktToken::Word(w) => {
      pos.val = pos.val + 1
      match tokens[pos.val] {
        WktToken::LBracket => {
          pos.val = pos.val + 1
          let children : Array[WktNode] = []
          match tokens[pos.val] {
            WktToken::RBracket => {
              pos.val = pos.val + 1
              return WktNode::Node(w.to_upper(), children)
            }
            _ => ()
          }
          while true {
            children.push(parse_node_at(tokens, pos))
            match tokens[pos.val] {
              WktToken::Comma => pos.val = pos.val + 1
              WktToken::RBracket => {
                pos.val = pos.val + 1
                break
              }
              _ =>
                raise @types.ProjError::ParseError(
                  "expected ',' or ']' in WKT node \{w}",
                )
            }
          }
          WktNode::Node(w.to_upper(), children)
        }
        _ => WktNode::Ident(w)
      }
    }
    _ => raise @types.ProjError::ParseError("unexpected token in WKT")
  }
}

///|
/// Parse any WKT1 or WKT2 string into a `WktNode` AST.
pub fn parse_wkt_ast(input : String) -> WktNode raise @types.ProjError {
  let tokens = tokenize_wkt(input)
  match tokens[0] {
    WktToken::Eof => raise @types.ProjError::ParseError("empty WKT string")
    _ => ()
  }
  let pos : Ref[Int32] = { val: 0, }
  let root = parse_node_at(tokens, pos)
  match tokens[pos.val] {
    WktToken::Eof => root
    _ =>
      raise @types.ProjError::ParseError("trailing tokens after WKT root node")
  }
}

///|
pub fn find_child(node : WktNode, keyword : String) -> WktNode? {
  let target = keyword.to_upper()
  match node {
    WktNode::Node(_, children) => {
      for i = 0; i < children.length(); i = i + 1 {
        match children[i] {
          WktNode::Node(k, _) if k == target => return Some(children[i])
          _ => ()
        }
      }
      None
    }
    _ => None
  }
}

///|
pub fn find_children(node : WktNode, keyword : String) -> Array[WktNode] {
  let target = keyword.to_upper()
  let out : Array[WktNode] = []
  match node {
    WktNode::Node(_, children) =>
      for i = 0; i < children.length(); i = i + 1 {
        match children[i] {
          WktNode::Node(k, _) if k == target => out.push(children[i])
          _ => ()
        }
      }
    _ => ()
  }
  out
}

///|
pub fn first_str(node : WktNode) -> String? {
  match node {
    WktNode::Node(_, children) if children.length() > 0 =>
      match children[0] {
        WktNode::Str(s) => Some(s)
        _ => None
      }
    _ => None
  }
}
