-- PRAKTIKUM 2: PARTISI, database project
-- Jalankan per blok di Shell XAMPP (salin-tempel), screenshot sesuai label SS.
-- Tabel asli tidak diubah: partisi InnoDB tidak mendukung foreign key,
-- jadi dipakai tabel salinan tanpa foreign key.
use project;

-- SS1: kondisi awal
show tables;
select plugin_name, plugin_status from information_schema.plugins where plugin_name='partition';

-- SS2: RANGE
create table tb_pendaftaran_range (
  id_pendaftaran int auto_increment,
  id_pengguna int not null,
  id_kursus int not null,
  tanggal_daftar date not null,
  primary key (id_pendaftaran, tanggal_daftar)
)
partition by range (year(tanggal_daftar)) (
  partition p2024 values less than (2025),
  partition p2025 values less than (2026),
  partition p2026 values less than (2027),
  partition pmax values less than maxvalue
);
insert into tb_pendaftaran_range select * from tb_pendaftaran;
insert into tb_pendaftaran_range (id_pengguna,id_kursus,tanggal_daftar) values
(2,2,'2024-05-10'),(3,1,'2025-08-17'),(2,1,'2027-01-05');
select * from tb_pendaftaran_range partition (p2026);

-- SS3: LIST COLUMNS
create table tb_materi_list (
  id_materi int not null, id_kursus int not null,
  judul varchar(150) not null, isi text not null,
  kategori varchar(20) not null,
  primary key (id_materi, kategori)
)
partition by list columns (kategori) (
  partition p_bahasa values in ('grammar','vocabulary'),
  partition p_lisan values in ('listening','speaking')
);
insert into tb_materi_list select * from tb_materi;
select * from tb_materi_list partition (p_lisan);

-- SS4: RANGE COLUMNS
create table tb_kuis_range (
  id_kuis int not null, id_kursus int not null,
  judul varchar(150) not null, tanggal date not null,
  primary key (id_kuis, tanggal)
)
partition by range columns (tanggal) (
  partition p_des1 values less than ('2026-12-25'),
  partition p_des2 values less than ('2027-01-01'),
  partition p_next values less than (maxvalue)
);
insert into tb_kuis_range select * from tb_kuis;
select * from tb_kuis_range partition (p_des2);

-- SS5: HASH dan LINEAR HASH
create table tb_pendaftaran_hash (
  id_pendaftaran int not null, id_pengguna int not null,
  id_kursus int not null, tanggal_daftar date not null,
  primary key (id_pendaftaran, id_kursus)
) partition by hash (id_kursus) partitions 4;
insert into tb_pendaftaran_hash select * from tb_pendaftaran;
create table tb_pendaftaran_linear like tb_pendaftaran_hash;
alter table tb_pendaftaran_linear partition by linear hash (id_kursus) partitions 4;
show create table tb_pendaftaran_linear\G

-- SS6: KEY
create table tb_pengguna_key (
  id_pengguna int not null, nama varchar(100) not null,
  email varchar(100) not null, password varchar(255) not null,
  peran enum('siswa','pengajar') default 'siswa',
  primary key (id_pengguna, email), unique (email)
) partition by key (email) partitions 3;
insert into tb_pengguna_key select * from tb_pengguna;
select partition_name, table_rows from information_schema.partitions
where table_schema='project' and table_name='tb_pengguna_key';

-- SS7: SUBPARTITION
create table tb_kuis_sub (
  id_kuis int not null, id_kursus int not null,
  judul varchar(150) not null, tanggal date not null,
  primary key (id_kuis, tanggal)
)
partition by range (year(tanggal))
subpartition by hash (month(tanggal)) subpartitions 2 (
  partition p2026 values less than (2027),
  partition pmax values less than maxvalue
);
insert into tb_kuis_sub select * from tb_kuis;
select partition_name, subpartition_name, table_rows from information_schema.partitions
where table_schema='project' and table_name='tb_kuis_sub';

-- SS8: NULL masuk ke partisi paling bawah pada RANGE
create table tb_uji_null (nilai int)
partition by range (nilai) (
  partition p0 values less than (50),
  partition p1 values less than (101)
);
insert into tb_uji_null values (null),(80);
select * from tb_uji_null partition (p0);

-- SS9: kelola partisi RANGE (pecah, hapus, kosongkan)
alter table tb_pendaftaran_range reorganize partition pmax into (
  partition p2027 values less than (2028),
  partition pmax values less than maxvalue
);
alter table tb_pendaftaran_range drop partition p2024;
alter table tb_pendaftaran_range truncate partition p2025;
show create table tb_pendaftaran_range\G

-- SS10: kelola LIST dan HASH
alter table tb_materi_list add partition (partition p_baca values in ('reading'));
alter table tb_pendaftaran_hash add partition partitions 2;
alter table tb_pendaftaran_hash coalesce partition 3;
show create table tb_materi_list\G
show create table tb_pendaftaran_hash\G

-- SS11: tukar partisi dengan tabel biasa
create table tb_arsip_2026 like tb_pendaftaran_range;
alter table tb_arsip_2026 remove partitioning;
alter table tb_pendaftaran_range exchange partition p2026 with table tb_arsip_2026;
select * from tb_arsip_2026;
select * from tb_pendaftaran_range;

-- SS12: pemeliharaan
alter table tb_pendaftaran_range rebuild partition p2027;
alter table tb_pendaftaran_range analyze partition p2027;
alter table tb_pendaftaran_range check partition p2027;
alter table tb_pendaftaran_range optimize partition p2027;

-- SS13: informasi partisi
select table_name, partition_name, partition_method, table_rows
from information_schema.partitions
where table_schema='project' and partition_name is not null;

-- SS14: partition pruning (lihat kolom "partitions")
explain partitions select * from tb_kuis_range where tanggal='2026-12-30';

-- SS15: batasan (dua perintah ini MEMANG harus error)
alter table tb_pendaftaran partition by hash (id_pendaftaran) partitions 2;
create table tb_uji_unik (id int primary key, email varchar(100))
partition by key (email) partitions 2;
