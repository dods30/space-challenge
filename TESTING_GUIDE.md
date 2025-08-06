# SQL Testing Guide for Space Travel Agent Algorithm

## Overview
This guide provides the SQLlite bash scripts required to set up the database

## Option 1: SQLite (Recommended for Quick Testing)

### Setup
1. **Install SQLite** (if not already installed):
   ```bash
   # macOS
   brew install sqlite
   
   # Ubuntu/Debian
   sudo apt-get install sqlite3
   
   # Windows: Download from sqlite.org
   ```


Run with the complete dataset:

### For SQLite:
1. Combine all three original SQL files into one:
   ```bash
   cat "space_travel_agents SQL Table.txt" "assignment_history SQL Table.txt" "bookings SQL Table.txt" > full_dataset.sql
   ```

2. Load into SQLite:
   ```bash
   sqlite3 space_travel_full.db < full_dataset.sql
   ```


