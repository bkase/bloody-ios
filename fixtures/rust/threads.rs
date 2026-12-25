//! Rust with its real standard library: threads, locks, channels, time, a hash map, standard input.

use std::collections::HashMap;
use std::io::BufRead;
use std::sync::{mpsc, Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

fn main() {
    let start = Instant::now();
    let total = Arc::new(Mutex::new(0u64));
    let (tx, rx) = mpsc::channel();
    let workers: Vec<_> = (0..4u64)
        .map(|i| {
            let (total, tx) = (total.clone(), tx.clone());
            thread::spawn(move || {
                for k in 0..10 {
                    thread::sleep(Duration::from_millis(5));
                    *total.lock().unwrap() += i * k;
                }
                tx.send(i).unwrap();
            })
        })
        .collect();
    drop(tx);
    let mut done: Vec<u64> = rx.iter().collect();
    done.sort();
    for w in workers {
        w.join().unwrap();
    }
    let counts = HashMap::from([("threads", done.len())]);
    println!("total={} done={done:?} counts={counts:?}", total.lock().unwrap());
    println!("ten sleeps of 5 ms took {} ms", start.elapsed().as_millis());
    for line in std::io::stdin().lock().lines() {
        println!("read {:?}", line.unwrap());
    }
    let caught = thread::spawn(|| -> u32 { "not a number".parse().unwrap_or(7) }).join();
    println!("last {caught:?}");
    std::process::exit(3);
}
