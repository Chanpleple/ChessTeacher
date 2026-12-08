create or replace function chess_private.increment70() returns trigger language plpgsql set search_path='' as $$
begin
 if new.clock_seconds>0 and new.v7_increment>0 and cardinality(new.moves)=cardinality(old.moves)+1 then
  if mod(cardinality(old.moves),2)=0 then new.white_ms:=new.white_ms+new.v7_increment*1000;else new.black_ms:=new.black_ms+new.v7_increment*1000;end if;
 end if;return new;
end $$;