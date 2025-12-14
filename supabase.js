import { createClient } from '@supabase/supabase-js'

const supabaseUrl = 'https://gpakpitthrvrachydgwz.supabase.co'
const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdwYWtwaXR0aHJ2cmFjaHlkZ3d6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjUwMzg1MDAsImV4cCI6MjA4MDYxNDUwMH0.ACV3YFE_S2Dt3sP_Pn4dv7GWQciXixnkjFrZdcgY_t4'

export const supabase = createClient(
  supabaseUrl,
  supabaseAnonKey
)