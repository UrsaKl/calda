import { supabase } from './supabase.js';

async function testConnection() {
  const { data, error } = await supabase
    .from('items') 
    .select('*')
    .limit(1); 

  if (error) {
    console.error('Ni ok:', error);
  } else {
    console.log('Je ok', data);
  }
}

testConnection();