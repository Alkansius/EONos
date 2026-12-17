//! Pure-Rust mathematical expression evaluator for the Eon OS App Drawer search bar.
//!
//! Supports `+`, `-`, `*` (`×`, `·`), `/` (`÷`), `%` (both modulo and smart percentage
//! like `200 + 15%` = `230` or `200 * 15%` = `30`), `^` / `**` (right-associative power),
//! unary `+`/`-`, parentheses, implicit multiplication (`2(3+4)`, `2pi`), decimal comma
//! (`12,5 + 2,5`), constants (`pi`, `π`, `e`), and functions (`sqrt`, `abs`, `sin`, `cos`,
//! `tan`, `log`, `ln`, `round`, `floor`, `ceil`).

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CalcResult {
    pub expression: String,
    pub formatted: String,
}

#[derive(Debug, Clone, PartialEq)]
enum Token {
    Number(f64),
    Ident(String),
    Plus,
    Minus,
    Star,
    Slash,
    Percent,
    Caret,
    LParen,
    RParen,
}

/// Evaluate a user search query as a math expression if it looks like a calculation.
///
/// Bare numbers (e.g. `"2026"`) or bare identifiers (e.g. `"firefox"`, `"e"`) return `None`
/// unless prefixed with `=`, so normal application search is never hijacked.
pub fn evaluate(raw_query: &str) -> Option<CalcResult> {
    let trimmed = raw_query.trim();
    if trimmed.is_empty() || trimmed.len() > 160 {
        return None;
    }

    let (explicit_eq, expr_str) = if let Some(rest) = trimmed.strip_prefix('=') {
        (true, rest.trim())
    } else {
        (false, trimmed)
    };
    if expr_str.is_empty() {
        return None;
    }

    let tokens = tokenize(expr_str)?;
    if tokens.is_empty() {
        return None;
    }

    // Require an operator, function call, parentheses, or explicit leading `=` so plain
    // numbers or app names (like "e" or "2048") don't trigger calculator mode.
    if !explicit_eq && !looks_like_calculation(&tokens) {
        return None;
    }

    let mut parser = Parser::new(&tokens);
    let value = parser.parse_expr()?;
    if !parser.is_at_end() || !value.is_finite() {
        return None;
    }

    Some(CalcResult {
        expression: expr_str.to_owned(),
        formatted: format_number(value),
    })
}

fn looks_like_calculation(tokens: &[Token]) -> bool {
    let has_op = tokens.iter().any(|t| {
        matches!(
            t,
            Token::Plus | Token::Minus | Token::Star | Token::Slash | Token::Percent | Token::Caret
        )
    });
    if has_op {
        return true;
    }
    // Function call such as `sqrt(144)` or `sin(0)` or parenthesized expression `(2+3)`
    tokens.windows(2).any(|w| {
        matches!((&w[0], &w[1]), (Token::Ident(_), Token::LParen))
            || matches!((&w[0], &w[1]), (Token::Number(_), Token::LParen | Token::Ident(_)))
    })
}

fn tokenize(input: &str) -> Option<Vec<Token>> {
    let mut tokens = Vec::new();
    let chars: Vec<char> = input.chars().collect();
    let mut i = 0;

    while i < chars.len() {
        let ch = chars[i];
        if ch.is_whitespace() {
            i += 1;
            continue;
        }

        if ch.is_ascii_digit() || ch == '.' || ch == ',' {
            let start = i;
            let mut seen_dot = false;
            while i < chars.len() {
                let c = chars[i];
                if c.is_ascii_digit() {
                    i += 1;
                } else if (c == '.' || c == ',') && !seen_dot {
                    seen_dot = true;
                    i += 1;
                } else {
                    break;
                }
            }
            let num_raw: String = chars[start..i]
                .iter()
                .map(|&c| if c == ',' { '.' } else { c })
                .collect();
            if num_raw == "." {
                return None;
            }
            let val: f64 = num_raw.parse().ok()?;
            tokens.push(Token::Number(val));
            continue;
        }

        if ch == 'π' {
            tokens.push(Token::Ident("pi".to_owned()));
            i += 1;
            continue;
        }

        if ch.is_ascii_alphabetic() {
            let start = i;
            while i < chars.len() && chars[i].is_ascii_alphabetic() {
                i += 1;
            }
            let ident: String = chars[start..i]
                .iter()
                .collect::<String>()
                .to_ascii_lowercase();
            if !is_known_ident(&ident) {
                return None;
            }
            tokens.push(Token::Ident(ident));
            continue;
        }

        match ch {
            '+' => tokens.push(Token::Plus),
            '-' | '−' | '–' => tokens.push(Token::Minus),
            '*' => {
                if i + 1 < chars.len() && chars[i + 1] == '*' {
                    tokens.push(Token::Caret);
                    i += 1;
                } else {
                    tokens.push(Token::Star);
                }
            }
            '×' | '·' => tokens.push(Token::Star),
            '/' | '÷' => tokens.push(Token::Slash),
            '%' => tokens.push(Token::Percent),
            '^' => tokens.push(Token::Caret),
            '(' => tokens.push(Token::LParen),
            ')' => tokens.push(Token::RParen),
            _ => return None,
        }
        i += 1;
    }

    Some(tokens)
}

fn is_known_ident(ident: &str) -> bool {
    matches!(
        ident,
        "pi" | "e"
            | "sqrt"
            | "abs"
            | "sin"
            | "cos"
            | "tan"
            | "log"
            | "ln"
            | "round"
            | "floor"
            | "ceil"
    )
}

struct Parser<'a> {
    tokens: &'a [Token],
    pos: usize,
}

impl<'a> Parser<'a> {
    fn new(tokens: &'a [Token]) -> Self {
        Self { tokens, pos: 0 }
    }

    fn is_at_end(&self) -> bool {
        self.pos >= self.tokens.len()
    }

    fn peek(&self) -> Option<&Token> {
        self.tokens.get(self.pos)
    }

    fn peek_next(&self) -> Option<&Token> {
        self.tokens.get(self.pos + 1)
    }

    fn bump(&mut self) -> Option<&Token> {
        let tok = self.tokens.get(self.pos);
        if tok.is_some() {
            self.pos += 1;
        }
        tok
    }

    fn parse_expr(&mut self) -> Option<f64> {
        self.parse_add_sub()
    }

    fn parse_add_sub(&mut self) -> Option<f64> {
        let mut left = self.parse_mul_div()?;
        while let Some(op) = self.peek().cloned() {
            match op {
                Token::Plus | Token::Minus => {
                    self.bump();
                    let (rhs, is_percent) = self.parse_term_with_percent_flag()?;
                    let delta = if is_percent { left * rhs } else { rhs };
                    if matches!(op, Token::Plus) {
                        left += delta;
                    } else {
                        left -= delta;
                    }
                }
                _ => break,
            }
        }
        Some(left)
    }

    fn parse_term_with_percent_flag(&mut self) -> Option<(f64, bool)> {
        let start = self.pos;
        let val = self.parse_mul_div()?;
        // Check if the term ended with a standalone postfix `%` (e.g. `200 + 15%`).
        let ended_with_pct = self.pos > start
            && matches!(self.tokens.get(self.pos - 1), Some(Token::Percent))
            && !self.tokens[start..self.pos - 1]
                .iter()
                .any(|t| matches!(t, Token::Star | Token::Slash));
        Some((val, ended_with_pct))
    }

    fn parse_mul_div(&mut self) -> Option<f64> {
        let mut left = self.parse_power()?;
        loop {
            match self.peek() {
                Some(Token::Star) => {
                    self.bump();
                    left *= self.parse_power()?;
                }
                Some(Token::Slash) => {
                    self.bump();
                    let rhs = self.parse_power()?;
                    if rhs == 0.0 {
                        return None;
                    }
                    left /= rhs;
                }
                Some(Token::Percent) => {
                    // If followed by a value starter, treat `%` as modulo (`10 % 3 = 1`);
                    // otherwise treat as postfix percentage (`15% = 0.15`).
                    if self.peek_next().is_some_and(starts_primary) {
                        self.bump();
                        let rhs = self.parse_power()?;
                        if rhs == 0.0 {
                            return None;
                        }
                        left %= rhs;
                    } else {
                        self.bump();
                        left /= 100.0;
                    }
                }
                // Implicit multiplication: `2(3+4)` or `2pi`
                Some(Token::LParen | Token::Ident(_)) => {
                    left *= self.parse_power()?;
                }
                _ => break,
            }
        }
        Some(left)
    }

    fn parse_power(&mut self) -> Option<f64> {
        let base = self.parse_unary()?;
        if matches!(self.peek(), Some(Token::Caret)) {
            self.bump();
            let exp = self.parse_power()?;
            Some(base.powf(exp))
        } else {
            Some(base)
        }
    }

    fn parse_unary(&mut self) -> Option<f64> {
        match self.peek() {
            Some(Token::Plus) => {
                self.bump();
                self.parse_unary()
            }
            Some(Token::Minus) => {
                self.bump();
                Some(-self.parse_unary()?)
            }
            _ => self.parse_postfix_percent(),
        }
    }

    fn parse_postfix_percent(&mut self) -> Option<f64> {
        let mut val = self.parse_primary()?;
        while matches!(self.peek(), Some(Token::Percent))
            && !self.peek_next().is_some_and(starts_primary)
        {
            self.bump();
            val /= 100.0;
        }
        Some(val)
    }

    fn parse_primary(&mut self) -> Option<f64> {
        match self.bump()?.clone() {
            Token::Number(n) => Some(n),
            Token::LParen => {
                let inner = self.parse_expr()?;
                if !matches!(self.bump(), Some(Token::RParen)) {
                    return None;
                }
                Some(inner)
            }
            Token::Ident(name) => match name.as_str() {
                "pi" => Some(std::f64::consts::PI),
                "e" => Some(std::f64::consts::E),
                func => {
                    if !matches!(self.bump(), Some(Token::LParen)) {
                        return None;
                    }
                    let arg = self.parse_expr()?;
                    if !matches!(self.bump(), Some(Token::RParen)) {
                        return None;
                    }
                    apply_func(func, arg)
                }
            },
            _ => None,
        }
    }
}

fn starts_primary(tok: &Token) -> bool {
    matches!(
        tok,
        Token::Number(_) | Token::Ident(_) | Token::LParen | Token::Plus | Token::Minus
    )
}

fn apply_func(name: &str, x: f64) -> Option<f64> {
    let val = match name {
        "sqrt" => {
            if x < 0.0 {
                return None;
            }
            x.sqrt()
        }
        "abs" => x.abs(),
        "sin" => x.sin(),
        "cos" => x.cos(),
        "tan" => x.tan(),
        "log" => {
            if x <= 0.0 {
                return None;
            }
            x.log10()
        }
        "ln" => {
            if x <= 0.0 {
                return None;
            }
            x.ln()
        }
        "round" => x.round(),
        "floor" => x.floor(),
        "ceil" => x.ceil(),
        _ => return None,
    };
    val.is_finite().then_some(val)
}

fn format_number(value: f64) -> String {
    let v = if value.abs() < 1e-12 { 0.0 } else { value };
    if v.abs() >= 1e13 || (v != 0.0 && v.abs() < 1e-7) {
        return format!("{v:.6e}");
    }
    // Round to 10 significant fractional digits to suppress IEEE-754 noise like 0.1 + 0.2.
    let rounded = (v * 1e10).round() / 1e10;
    let mut s = format!("{rounded:.10}");
    if s.contains('.') {
        while s.ends_with('0') {
            s.pop();
        }
        if s.ends_with('.') {
            s.pop();
        }
    }
    if s == "-0" { "0".to_owned() } else { s }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn evaluates_basic_arithmetic_and_precedence() {
        assert_eq!(evaluate("2 + 2").unwrap().formatted, "4");
        assert_eq!(evaluate("2 + 3 * 4").unwrap().formatted, "14");
        assert_eq!(evaluate("(2 + 3) * 4").unwrap().formatted, "20");
        assert_eq!(evaluate("0.1 + 0.2").unwrap().formatted, "0.3");
        assert_eq!(evaluate("12,5 * 4").unwrap().formatted, "50");
        assert_eq!(evaluate("2^10").unwrap().formatted, "1024");
        assert_eq!(evaluate("2(3 + 4)").unwrap().formatted, "14");
    }

    #[test]
    fn evaluates_percentages_and_functions() {
        assert_eq!(evaluate("200 + 15%").unwrap().formatted, "230");
        assert_eq!(evaluate("200 - 10%").unwrap().formatted, "180");
        assert_eq!(evaluate("200 * 15%").unwrap().formatted, "30");
        assert_eq!(evaluate("10 % 3").unwrap().formatted, "1");
        assert_eq!(evaluate("sqrt(144)").unwrap().formatted, "12");
        assert_eq!(evaluate("=pi").unwrap().formatted, "3.1415926536");
    }

    #[test]
    fn ignores_non_math_queries() {
        assert!(evaluate("").is_none());
        assert!(evaluate("firefox").is_none());
        assert!(evaluate("e").is_none());
        assert!(evaluate("2026").is_none());
        assert!(evaluate("1 / 0").is_none());
        assert!(evaluate("sqrt(-1)").is_none());
    }
}
