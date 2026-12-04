//! `rvault`: command-line front end over `vault-core` (DESIGN.md §9). Business logic lives in the core.

mod cli;
mod clipboard;
mod cmd;
mod config;
mod error;
mod output;
mod prompt;
mod query;
mod strength;

use std::process::ExitCode;

use clap::Parser;

use cli::{Cli, Command};
use cmd::{Ctx, entries, generate, vault};

fn main() -> ExitCode {
    let cli = Cli::parse();
    match run(cli) {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("error: {e:#}");
            ExitCode::from(error::exit_code(&e))
        }
    }
}

fn run(cli: Cli) -> anyhow::Result<()> {
    // The clipboard helper must not touch config or stdin prompts.
    if let Command::Clip(a) = &cli.command {
        return clipboard::run_helper(a.secs);
    }
    let mut ctx = Ctx::new(cli.vault, cli.password_stdin)?;
    match cli.command {
        Command::Init(a) => vault::init(&mut ctx, a),
        Command::Add(a) => entries::add(&mut ctx, a),
        Command::Get(a) => entries::get(&mut ctx, a),
        Command::Edit(a) => entries::edit(&mut ctx, a),
        Command::Rm(a) => entries::rm(&mut ctx, a),
        Command::Ls(a) => entries::ls(&mut ctx, a),
        Command::Search(a) => entries::search(&mut ctx, a),
        Command::History(a) => entries::history(&mut ctx, a),
        Command::Gen(a) => generate::run(a, ctx.config.clipboard_clear_secs),
        Command::Merge(a) => vault::merge(&mut ctx, a),
        Command::Passwd(a) => vault::passwd(&mut ctx, a),
        Command::Kdf(a) => vault::kdf(&mut ctx, a),
        Command::Backup(c) => vault::backup(&mut ctx, c),
        Command::Verify => vault::verify(&mut ctx),
        Command::Clip(_) => unreachable!("handled above"),
    }
}
